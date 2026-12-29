//
//  TweakCoreView.swift
//  KernelX
//
//  TweakCore port from Hvrizxn (nyushagn12/Hvrizxn, GPL-3.0): rootless .deb
//  package manager with kernel-based tweak injection. TweakCore runs its own
//  Terminus kernel stack and watcher daemon, separate from KernelX's lara
//  exploit session.
//

import Combine
import SwiftUI
import UniformTypeIdentifiers

extension TCDebPackage: Identifiable {
    public var id: String { packageID + "@" + version }
}

struct TCRepoSource: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let url: String
    let subtitle: String
}

@MainActor
final class TweakCoreModel: ObservableObject {
    static let shared = TweakCoreModel()

    @Published var logLines: [String] = []
    @Published var statusText = "TweakCore is ready"
    @Published var isExploiting = false
    @Published var isInstalling = false
    @Published var isLoadingRepos = false
    @Published var packages: [TCDebPackage] = []
    @Published var installed: [TCDebPackage] = []
    @Published var selectedPackage: TCDebPackage?
    @Published var pendingDebURL: URL?
    @Published var lastError: String?

    let repos: [TCRepoSource] = [
        TCRepoSource(name: "Havoc", url: "https://havoc.app/",
                     subtitle: "Rootless tweaks and themes"),
        TCRepoSource(name: "Chariz", url: "https://repo.chariz.com/",
                     subtitle: "Popular rootless repository"),
        TCRepoSource(name: "BigBoss", url: "https://apt.thebigboss.org/repofiles/cydia/",
                     subtitle: "Classic Cydia repository"),
        TCRepoSource(name: "Bingner", url: "https://apt.bingner.com/",
                     subtitle: "Procursus / rootless packages"),
    ]

    private init() {
        refreshInstalled()
    }

    var isExploited: Bool { TCKernel.shared().isReady }

    func appendLog(_ line: String) {
        let clean = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        logLines.append(clean)
        if logLines.count > 500 {
            logLines.removeFirst(logLines.count - 500)
        }
    }

    func refreshInstalled() {
        installed = TCDeb.shared().installedPackages()
    }

    func refreshLogs() {
        DispatchQueue.global(qos: .userInitiated).async {
            let text = TCWatcher.shared().tailLogs(200)
            DispatchQueue.main.async {
                let lines = text.components(separatedBy: "\n").filter { !$0.isEmpty }
                if !lines.isEmpty { self.logLines = lines }
            }
        }
    }

    func runExploit() {
        guard !isExploiting else { return }
        isExploiting = true
        lastError = nil
        statusText = "Starting TweakCore watcher…"
        appendLog("Starting TweakCore watcher…")
        DispatchQueue.global(qos: .userInitiated).async {
            let watcher = TCWatcher.shared()
            if !watcher.tcEnsureRunning() {
                DispatchQueue.main.async {
                    self.isExploiting = false
                    self.statusText = "Watcher failed to start"
                    self.lastError = "TweakCore watcher failed to start"
                    self.appendLog("Watcher failed to start")
                }
                return
            }
            DispatchQueue.main.async {
                self.appendLog("Watcher ready; starting KernelX kernel access…")
            }
            let response = watcher.tcSend("EXPLOIT")
            DispatchQueue.main.async {
                self.isExploiting = false
                if let response = response, response.hasPrefix("OK") {
                    self.statusText = "TweakCore kernel access ready"
                    self.appendLog("[TweakCore] \(response)")
                    self.appendLog("TweakCore hook installed into SpringBoard.")
                    self.refreshInstalled()
                } else {
                    let message = response ?? "Exploit failed"
                    self.statusText = "TweakCore exploit failed"
                    self.lastError = message.replacingOccurrences(of: "ERR ", with: "")
                    self.appendLog(message)
                }
            }
        }
    }

    func refreshRepositories() {
        guard !isLoadingRepos else { return }
        isLoadingRepos = true
        lastError = nil
        let repoSnapshot = repos
        DispatchQueue.global(qos: .userInitiated).async {
            var fetched: [TCDebPackage] = []
            let semaphore = DispatchSemaphore(value: 0)
            let group = DispatchGroup()
            let lock = NSLock()
            for repo in repoSnapshot {
                group.enter()
                TweakCoreModel.fetchPackages(for: repo) { list in
                    lock.lock()
                    fetched.append(contentsOf: list)
                    lock.unlock()
                    group.leave()
                }
            }
            group.notify(queue: .global()) {
                semaphore.signal()
            }
            _ = semaphore.wait(timeout: .now() + 30)
            lock.lock()
            let all = fetched
            lock.unlock()
            let sorted = all.sorted {
                ($0.name.lowercased(), $0.packageID) <
                ($1.name.lowercased(), $1.packageID)
            }
            DispatchQueue.main.async {
                if !sorted.isEmpty { self.packages = sorted }
                if sorted.isEmpty && self.lastError == nil {
                    self.lastError = "No packages loaded from the sources"
                }
                self.isLoadingRepos = false
            }
        }
    }

    nonisolated static func fetchPackages(for repo: TCRepoSource,
                                          completion: @escaping ([TCDebPackage]) -> Void) {
        guard let base = URL(string: repo.url) else {
            completion([]); return
        }
        let candidates = [base.appendingPathComponent("Packages.gz"),
                          base.appendingPathComponent("Packages")]
        func attempt(_ index: Int) {
            guard index < candidates.count else {
                completion([]); return
            }
            var request = URLRequest(url: candidates[index])
            request.timeoutInterval = 12
            request.setValue("TweakCore/1.0", forHTTPHeaderField: "User-Agent")
            URLSession.shared.dataTask(with: request) { data, response, _ in
                guard let data = data, !data.isEmpty,
                      let http = response as? HTTPURLResponse,
                      (200..<300).contains(http.statusCode) else {
                    attempt(index + 1)
                    return
                }
                var plain: Data? = data
                if data.count >= 2, data[0] == 0x1f, data[1] == 0x8b {
                    var error: NSError?
                    plain = TCGunzipData(data, &error)
                }
                guard let plain = plain else {
                    attempt(index + 1)
                    return
                }
                let parsed = TCParsePackagesIndex(plain, repo.url, repo.name)
                completion(parsed)
            }.resume()
        }
        attempt(0)
    }

    func copyToInbox(_ source: URL) -> URL? {
        let fm = FileManager.default
        let inbox = TCVirtualFS.shared().inboxPath
        try? fm.createDirectory(atPath: inbox, withIntermediateDirectories: true)
        let dest = URL(fileURLWithPath: inbox)
            .appendingPathComponent(source.lastPathComponent)
        try? fm.removeItem(at: dest)
        do {
            try fm.copyItem(at: source, to: dest)
            return dest
        } catch {
            lastError = error.localizedDescription
            return nil
        }
    }

    func openDeb(_ url: URL) {
        guard let local = copyToInbox(url) else { return }
        guard let pkg = TCDeb.shared().tcInspect(local.path) else {
            lastError = TCDeb.shared().lastSimpleError.isEmpty
                ? "Could not read .deb" : TCDeb.shared().lastSimpleError
            return
        }
        pkg.localPath = local.path
        selectedPackage = pkg
    }

    func handleIncomingURL(_ url: URL) {
        if url.scheme == "file" || url.pathExtension.lowercased() == "deb" {
            pendingDebURL = url
            statusText = "Shared .deb waiting. Open TweakCore to install it."
        }
    }

    func install(_ pkg: TCDebPackage) {
        guard !isInstalling else { return }
        isInstalling = true
        lastError = nil
        DispatchQueue.global(qos: .userInitiated).async {
            var localPath = pkg.localPath
            if localPath == nil {
                guard let base = URL(string: pkg.repoURL),
                      let remote = URL(string: pkg.filename, relativeTo: base)?.absoluteURL else {
                    DispatchQueue.main.async {
                        self.isInstalling = false
                        self.lastError = "Package has no download URL"
                    }
                    return
                }
                let semaphore = DispatchSemaphore(value: 0)
                var downloaded: URL?
                URLSession.shared.downloadTask(with: remote) { url, _, _ in
                    if let url = url {
                        let debs = URL(fileURLWithPath: TCVirtualFS.shared().rootPath)
                            .appendingPathComponent("Debs")
                        try? FileManager.default.createDirectory(at: debs,
                            withIntermediateDirectories: true)
                        let dest = debs.appendingPathComponent(
                            (pkg.packageID + "_" + pkg.version + ".deb")
                                .replacingOccurrences(of: "/", with: "_"))
                        try? FileManager.default.removeItem(at: dest)
                        if (try? FileManager.default.copyItem(at: url, to: dest)) != nil {
                            downloaded = dest
                        }
                    }
                    semaphore.signal()
                }.resume()
                _ = semaphore.wait(timeout: .now() + 60)
                localPath = downloaded?.path
            }
            guard let path = localPath else {
                DispatchQueue.main.async {
                    self.isInstalling = false
                    self.lastError = "Download failed"
                }
                return
            }
            let watcher = TCWatcher.shared()
            var response: String? = nil
            if watcher.tcEnsureRunning() {
                response = watcher.tcSend("INSTALL \(path)")
            }
            var ok = response?.hasPrefix("OK") == true
            if !ok {
                ok = TCDeb.shared().tcInstall(path)
            }
            if !ok {
                DispatchQueue.main.async {
                    self.isInstalling = false
                    let fallback = response ?? "Install failed"
                    let detail = TCDeb.shared().lastSimpleError
                    self.lastError = detail.isEmpty ? fallback : detail
                }
                return
            }
            DispatchQueue.main.async {
                self.isInstalling = false
                self.refreshInstalled()
                self.appendLog("Installed \(pkg.name) \(pkg.version)")
            }
        }
    }

    func uninstall(_ pkg: TCDebPackage) {
        if TCDeb.shared().tcUninstall(pkg.packageID) {
            refreshInstalled()
            appendLog("Uninstalled \(pkg.name)")
        } else {
            let detail = TCDeb.shared().lastSimpleError
            lastError = detail.isEmpty ? "Uninstall failed" : detail
        }
    }

    func respring() {
        DispatchQueue.global(qos: .userInitiated).async {
            let watcher = TCWatcher.shared()
            var response: String? = nil
            if watcher.tcEnsureRunning() {
                response = watcher.tcSend("RESPRING")
            }
            if response?.hasPrefix("OK") != true {
                _ = TCInjector.shared().tcRespring()
            }
            DispatchQueue.main.async {
                self.appendLog("SpringBoard restart requested (TweakCore watcher stays alive)")
            }
        }
    }
}

struct TweakCoreView: View {
    @StateObject private var model = TweakCoreModel.shared
    @ObservedObject private var theme = AppTheme.shared
    @State private var showDebPicker = false

    private var debTypes: [UTType] {
        if let type = UTType(filenameExtension: "deb") { return [type] }
        return [.data]
    }

    var body: some View {
        List {
            Section {
                HStack(spacing: 10) {
                    Circle()
                        .fill(model.isExploiting ? Color.orange :
                                (model.isExploited ? Color.green : Color.secondary))
                        .frame(width: 9, height: 9)
                    Text(model.statusText)
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    if model.isExploiting || model.isInstalling {
                        ProgressView()
                    }
                }
                Button("Run TweakCore Exploit") { model.runExploit() }
                    .disabled(model.isExploiting)
                Button("Respring SpringBoard") { model.respring() }
                Button("Install .deb File…") { showDebPicker = true }
            } header: {
                HeaderLabel(text: "TweakCore", icon: "shippingbox")
            } footer: {
                Text("TweakCore reuses KernelX's kernel access and RemoteCall engine, so it supports the same phones as the KernelX exploit. Run the KernelX exploit on the KernelX tab first, then tap Run TweakCore Exploit. TweakCore injects rootless .deb tweaks into mobile processes.")
            }

            Section("Package Manager") {
                NavigationLink("Packages (\(model.packages.count))") {
                    TweakCorePackagesView(model: model)
                }
                NavigationLink("Sources (\(model.repos.count))") {
                    TweakCoreSourcesView(model: model)
                }
                NavigationLink("Installed (\(model.installed.count))") {
                    TweakCoreInstalledView(model: model)
                }
                NavigationLink("TweakCore Logs") {
                    TweakCoreLogView(model: model)
                }
            }

            if let error = model.lastError {
                Section("Last Error") {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
            if let pending = model.pendingDebURL {
                Section("Shared Package") {
                    Button("Open \(pending.lastPathComponent)") {
                        model.pendingDebURL = nil
                        model.openDeb(pending)
                    }
                }
            }
        }
        .kxThemedList()
        .tint(theme.accent)
        .navigationTitle("TweakCore")
        .fileImporter(isPresented: $showDebPicker, allowedContentTypes: debTypes) { result in
            switch result {
            case .success(let url):
                let didAccess = url.startAccessingSecurityScopedResource()
                model.openDeb(url)
                if didAccess { url.stopAccessingSecurityScopedResource() }
            case .failure(let error):
                model.lastError = error.localizedDescription
            }
        }
        .sheet(item: $model.selectedPackage) { pkg in
            TCInstallSheet(model: model, package: pkg)
        }
        .onAppear {
            model.refreshInstalled()
            if let pending = model.pendingDebURL {
                model.pendingDebURL = nil
                model.openDeb(pending)
            }
        }
    }
}

struct TweakCorePackagesView: View {
    @ObservedObject var model: TweakCoreModel
    @ObservedObject private var theme = AppTheme.shared
    @State private var query = ""
    @State private var didLoad = false

    private var filtered: [TCDebPackage] {
        guard !query.isEmpty else { return model.packages }
        return model.packages.filter {
            $0.name.localizedCaseInsensitiveContains(query) ||
            $0.packageID.localizedCaseInsensitiveContains(query) ||
            $0.packageDescription.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        List {
            if model.packages.isEmpty && model.isLoadingRepos {
                HStack(spacing: 12) {
                    ProgressView()
                    Text("Loading repositories…").foregroundStyle(.secondary)
                }
            } else if filtered.isEmpty {
                Text("No packages. Tap Refresh or share a .deb file to KernelX.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(filtered) { pkg in
                    Button {
                        model.selectedPackage = pkg
                    } label: {
                        TCPackageRow(pkg: pkg)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .kxThemedList()
        .tint(theme.accent)
        .navigationTitle("Packages")
        .searchable(text: $query, prompt: "Search tweaks")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Refresh", systemImage: "arrow.clockwise") {
                    model.refreshRepositories()
                }
            }
        }
        .onAppear {
            if !model.packages.isEmpty || didLoad { return }
            didLoad = true
            model.refreshRepositories()
        }
    }
}

struct TCPackageRow: View {
    let pkg: TCDebPackage

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "puzzlepiece.extension.fill")
                .font(.system(size: 18, weight: .semibold))
                .frame(width: 36, height: 36)
                .background(Color.accentColor.opacity(0.15))
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(pkg.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Spacer()
                    Text(pkg.version)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                }
                Text(pkg.packageDescription.isEmpty ? pkg.packageID : pkg.packageDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                Text(pkg.repoName.isEmpty ? "Local .deb" : pkg.repoName)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

struct TweakCoreSourcesView: View {
    @ObservedObject var model: TweakCoreModel
    @ObservedObject private var theme = AppTheme.shared

    var body: some View {
        List {
            Section("Preinstalled Sources") {
                ForEach(model.repos) { repo in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(repo.name).font(.headline)
                        Text(repo.subtitle).font(.caption).foregroundStyle(.secondary)
                        Text(repo.url).font(.caption2.monospaced()).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }
            }
            Section("TweakCore") {
                LabeledContent("Root", value: TCVirtualFS.shared().rootPath)
                LabeledContent("Rootless prefix", value: "/var/jb → rootfs/var/jb")
                LabeledContent("KRW session", value: model.isExploited ? "live" : "not running")
            }
        }
        .kxThemedList()
        .tint(theme.accent)
        .navigationTitle("Sources")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Refresh", systemImage: "arrow.clockwise") {
                    model.refreshRepositories()
                }
            }
        }
    }
}

struct TweakCoreInstalledView: View {
    @ObservedObject var model: TweakCoreModel
    @ObservedObject private var theme = AppTheme.shared

    var body: some View {
        List {
            if model.installed.isEmpty {
                Text("Nothing installed. Packages you install appear here.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(model.installed) { pkg in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(pkg.name).font(.headline)
                            Spacer()
                            Text(pkg.version)
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                        }
                        Text(pkg.packageID)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                        if !pkg.tweakPaths.isEmpty {
                            Text("\(pkg.tweakPaths.count) injected dylib(s)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .swipeActions(edge: .trailing) {
                        Button("Uninstall", role: .destructive) {
                            model.uninstall(pkg)
                        }
                    }
                }
            }
        }
        .kxThemedList()
        .tint(theme.accent)
        .navigationTitle("Installed")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Respring", systemImage: "arrow.clockwise") {
                    model.respring()
                }
            }
        }
        .onAppear { model.refreshInstalled() }
    }
}

struct TweakCoreLogView: View {
    @ObservedObject var model: TweakCoreModel
    @ObservedObject private var theme = AppTheme.shared

    var body: some View {
        List {
            if model.logLines.isEmpty {
                Text("No log lines yet.").foregroundStyle(.secondary)
            } else {
                ForEach(Array(model.logLines.enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .kxThemedList()
        .tint(theme.accent)
        .navigationTitle("TweakCore Logs")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Refresh", systemImage: "arrow.clockwise") {
                    model.refreshLogs()
                }
            }
        }
        .onAppear { model.refreshLogs() }
    }
}

struct TCInstallSheet: View {
    @ObservedObject var model: TweakCoreModel
    let package: TCDebPackage
    @ObservedObject private var theme = AppTheme.shared

    private var isInstalled: Bool {
        model.installed.contains { $0.packageID == package.packageID }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(package.name)
                            .font(.title3.weight(.bold))
                        Text("\(package.packageID) · \(package.version)")
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                        Text(package.nativeTweakCore ? "Native TweakCore" : "Rootless deb · translated")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }

                if !package.packageDescription.isEmpty {
                    Section("Description") {
                        Text(package.packageDescription)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Details") {
                    LabeledContent("Architecture",
                                   value: package.architecture.isEmpty ? "all" : package.architecture)
                    LabeledContent("Section",
                                   value: package.section.isEmpty ? "Tweaks" : package.section)
                    if !package.repoName.isEmpty {
                        LabeledContent("Source", value: package.repoName)
                    }
                    LabeledContent("Storage", value: "/var/jb (virtual rootfs)")
                }

                Section {
                    if model.isInstalling {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Installing through TweakCore…")
                                .foregroundStyle(.secondary)
                        }
                    } else if isInstalled {
                        Button("Respring SpringBoard") { model.respring() }
                        Button("Uninstall", role: .destructive) {
                            model.uninstall(package)
                        }
                    } else {
                        Button("Install Package") {
                            model.install(package)
                        }
                    }
                }

                if let error = model.lastError {
                    Section {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
            }
            .kxThemedList()
            .tint(theme.accent)
            .navigationTitle("Package Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { model.selectedPackage = nil }
                }
            }
        }
    }
}
