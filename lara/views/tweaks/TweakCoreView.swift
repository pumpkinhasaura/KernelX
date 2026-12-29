//
//  TweakCoreView.swift
//  KernelX
//
//  TweakCore port from Hvrizxn (nyushagn12/Hvrizxn, GPL-3.0): rootless .deb
//  package manager with kernel-based tweak injection. TweakCore reuses
//  KernelX's kernel session, profile pack, and RemoteCall engine.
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
    @Published var packageVersions: [String: [TCDebPackage]] = [:]
    @Published var installed: [TCDebPackage] = []
    @Published var selectedPackage: TCDebPackage?
    @Published var pendingDebURL: URL?
    @Published var lastError: String?

    let repos: [TCRepoSource] = [
        TCRepoSource(name: "Havoc", url: "https://havoc.app/",
                     subtitle: "Rootless tweaks and themes"),
        TCRepoSource(name: "Chariz", url: "https://repo.chariz.com/",
                     subtitle: "Popular rootless repository"),
        TCRepoSource(name: "Twickd", url: "https://repo.twickd.com/",
                     subtitle: "Large rootless tweak repository"),
        TCRepoSource(name: "Packix", url: "https://repo.packix.com/",
                     subtitle: "Rootless tweaks and themes"),
        TCRepoSource(name: "ElleKit", url: "https://ellekit.space/",
                     subtitle: "Rootless injection framework packages"),
        TCRepoSource(name: "jjolano", url: "https://ios.jjolano.me/",
                     subtitle: "Shadow, Choicy, and related tweaks"),
    ]

    nonisolated static func isRootlessArch(_ arch: String) -> Bool {
        let a = arch.lowercased()
        return a.contains("arm64") || a == "all" || a.contains("tweakcore")
    }

    nonisolated static func versionIsNewer(_ a: String, _ b: String) -> Bool {
        let an = a.components(separatedBy: CharacterSet.decimalDigits.inverted)
            .compactMap { Int($0) }
        let bn = b.components(separatedBy: CharacterSet.decimalDigits.inverted)
            .compactMap { Int($0) }
        for i in 0..<max(an.count, bn.count) {
            let x = i < an.count ? an[i] : 0
            let y = i < bn.count ? bn[i] : 0
            if x != y { return x > y }
        }
        return a > b
    }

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
            // Repos list one row per version and per architecture. Keep one
            // row per package and remember all versions for the picker.
            let grouped = Dictionary(grouping: all, by: { $0.packageID })
            var versionMap: [String: [TCDebPackage]] = [:]
            var chosen: [TCDebPackage] = []
            for (id, raw) in grouped {
                var byVersion: [String: TCDebPackage] = [:]
                for pkg in raw {
                    guard let existing = byVersion[pkg.version] else {
                        byVersion[pkg.version] = pkg
                        continue
                    }
                    let newRootless = TweakCoreModel.isRootlessArch(pkg.architecture)
                    let oldRootless = TweakCoreModel.isRootlessArch(existing.architecture)
                    if newRootless && !oldRootless { byVersion[pkg.version] = pkg }
                }
                let versions = byVersion.values.sorted {
                    TweakCoreModel.versionIsNewer($0.version, $1.version)
                }
                let rootless = versions.filter { TweakCoreModel.isRootlessArch($0.architecture) }
                guard let best = rootless.first ?? versions.first else { continue }
                versionMap[id] = versions
                chosen.append(best)
            }
            let sorted = chosen.sorted {
                ($0.name.lowercased(), $0.packageID) <
                ($1.name.lowercased(), $1.packageID)
            }
            DispatchQueue.main.async {
                if !sorted.isEmpty {
                    self.packages = sorted
                    self.packageVersions = versionMap
                }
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
        if pkg.paid {
            lastError = "This is a paid package. Buy it on the \(pkg.repoName.isEmpty ? "source" : pkg.repoName) website, download the purchased .deb, then open it with Install .deb File…"
            return
        }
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
                var downloadFailure: String?
                URLSession.shared.downloadTask(with: remote) { url, response, error in
                    defer { semaphore.signal() }
                    if let http = response as? HTTPURLResponse,
                       !(200..<300).contains(http.statusCode) {
                        downloadFailure = "Download failed (HTTP \(http.statusCode)) from \(pkg.repoName.isEmpty ? "source" : pkg.repoName)"
                        return
                    }
                    if let error = error {
                        downloadFailure = "Download failed: \(error.localizedDescription)"
                        return
                    }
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
                }.resume()
                _ = semaphore.wait(timeout: .now() + 60)
                if let failure = downloadFailure {
                    DispatchQueue.main.async {
                        self.isInstalling = false
                        self.lastError = failure
                    }
                    return
                }
                localPath = downloaded?.path
            }
            guard let path = localPath else {
                DispatchQueue.main.async {
                    self.isInstalling = false
                    self.lastError = "Download failed"
                }
                return
            }
            // Verify the download is a real .deb before the watcher or installer
            // touches it. Paid packages often return an HTML or text notice.
            if TCDeb.shared().tcInspect(path) == nil {
                let detail = TCDeb.shared().lastSimpleError
                DispatchQueue.main.async {
                    self.isInstalling = false
                    self.lastError = detail.isEmpty ? "Downloaded file is not a valid .deb package" : detail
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
            $0.packageDescription.localizedCaseInsensitiveContains(query) ||
            $0.repoName.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        List {
            Section {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("Search tweaks, packages, or sources", text: $query)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if !query.isEmpty {
                        Button {
                            query = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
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

struct TCIconView: View {
    let urlString: String
    var size: CGFloat = 40

    var body: some View {
        Group {
            if !urlString.isEmpty, let url = URL(string: urlString) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    default:
                        fallback
                    }
                }
            } else {
                fallback
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
    }

    private var fallback: some View {
        Image(systemName: "puzzlepiece.extension.fill")
            .font(.system(size: size * 0.45, weight: .semibold))
            .foregroundStyle(Color.accentColor)
            .frame(width: size, height: size)
            .background(Color.accentColor.opacity(0.15))
    }
}

struct TCPackageRow: View {
    let pkg: TCDebPackage

    var body: some View {
        HStack(spacing: 12) {
            TCIconView(urlString: pkg.iconURL, size: 44)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(pkg.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Spacer()
                    if pkg.paid {
                        Text("Paid")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Color.orange.opacity(0.18))
                            .foregroundStyle(.orange)
                            .clipShape(Capsule())
                    }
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
                    let count = model.packages.filter { $0.repoName == repo.name }.count
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(repo.name).font(.headline)
                            Spacer()
                            if count > 0 {
                                Text("\(count) tweak(s)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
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
                    HStack(spacing: 12) {
                        TCIconView(urlString: pkg.iconURL, size: 38)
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
    @State private var selectedVersion = ""

    private var versions: [TCDebPackage] {
        if package.localPath != nil { return [package] }
        let list = model.packageVersions[package.packageID] ?? []
        return list.isEmpty ? [package] : list
    }

    private var activePackage: TCDebPackage {
        if package.localPath != nil { return package }
        return versions.first(where: { $0.version == selectedVersion })
            ?? versions.first ?? package
    }

    private var isInstalled: Bool {
        model.installed.contains { $0.packageID == activePackage.packageID }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        TCIconView(urlString: activePackage.iconURL, size: 56)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(activePackage.name)
                                .font(.title3.weight(.bold))
                            Text("\(activePackage.packageID) · \(activePackage.version)")
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                            Text(activePackage.paid ? "Paid package" :
                                (activePackage.nativeTweakCore ? "Native TweakCore" : "Rootless deb · translated"))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(activePackage.paid ? .orange : .secondary)
                        }
                    }
                }

                if !activePackage.packageDescription.isEmpty {
                    Section("Description") {
                        Text(activePackage.packageDescription)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                if versions.count > 1 {
                    Section("Version") {
                        Picker("Install version", selection: $selectedVersion) {
                            ForEach(versions, id: \.version) { item in
                                Text("\(item.version) · \(item.architecture.isEmpty ? "all" : item.architecture)")
                                    .tag(item.version)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                }

                Section("Details") {
                    LabeledContent("Version", value: activePackage.version)
                    LabeledContent("Architecture",
                                   value: activePackage.architecture.isEmpty ? "all" : activePackage.architecture)
                    LabeledContent("Section",
                                   value: activePackage.section.isEmpty ? "Tweaks" : activePackage.section)
                    if !activePackage.repoName.isEmpty {
                        LabeledContent("Source", value: activePackage.repoName)
                    }
                    LabeledContent("Storage", value: "/var/jb (virtual rootfs)")
                }

                if activePackage.paid {
                    Section("Paid Package") {
                        Text("This tweak is paid on \(activePackage.repoName.isEmpty ? "the source website" : activePackage.repoName). Buy it there, download the purchased .deb, then open it with Install .deb File…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section {
                    if model.isInstalling {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Installing through TweakCore…")
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Button(isInstalled ? "Install \(activePackage.version)" : "Install Package") {
                            model.install(activePackage)
                        }
                        .disabled(activePackage.paid)
                        if isInstalled {
                            Button("Respring SpringBoard") { model.respring() }
                            Button("Uninstall", role: .destructive) {
                                model.uninstall(activePackage)
                            }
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
            .onAppear {
                if selectedVersion.isEmpty { selectedVersion = package.version }
            }
        }
    }
}
