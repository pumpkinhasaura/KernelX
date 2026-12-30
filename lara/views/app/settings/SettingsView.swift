//
//  SettingsView.swift
//  KernelX
//
//  Created by ruter on 29.03.26.
//

import SwiftUI
import UIKit
import UniformTypeIdentifiers

enum method: String, CaseIterable {
    case vfs = "VFS"
    case sbx = "SBX"
    case hybrid = "Hybrid"
}

enum fmAppsDisplayMode: String, CaseIterable {
    case UUID = "UUID"
    case bundleID = "Bundle ID"
    case appName = "App Name"
}

enum logsdisplaymode: String, CaseIterable {
    case tabs = "In Tabs"
    case toolbar = "In Toolbar"
    case content = "Directly in ContentView"
}

struct SettingsView: View {
    @EnvironmentObject var mgr: laramgr
    @ObservedObject private var theme = AppTheme.shared
    @ObservedObject private var updater = UpdateCheckerLogic.shared
    
    @AppStorage("selectedMethod") private var selectedMethod: method = .hybrid
    @AppStorage("keepAlive") private var keepAlive: Bool = false
    @AppStorage("stashKRW") private var stashKRW: Bool = false
    @AppStorage("legacyExploitEngine") private var legacyExploitEngine: Bool = false
    @AppStorage("kx.usePartialRestore") private var usePartialRestore: Bool = false
    @AppStorage("kx.partialRestoreUseKernel") private var partialRestoreUseKernel: Bool = true
    @AppStorage("kx.kernelFileAccessOnly") private var kernelFileAccessOnly: Bool = true
    @AppStorage("kx.restartShortcutName") private var restartShortcutName: String = "Restart"
    @AppStorage("keepSpringBoardRemoteCallAliveIOS16") private var keepSpringBoardRemoteCallAliveIOS16: Bool = false
    
    @State private var dlingkcache: Bool = false
    @State private var showkcacheimport: Bool = false
    @State private var importingkcache: Bool = false
    @State private var showkcachetips: Bool = false
    @State private var stashingKRWNow: Bool = false
    @State private var refreshingProfile: Bool = false
    @State private var restartNotice: String? = nil
    
    @AppStorage("logsdisplaymode") private var selectedlogdisplaymode: logsdisplaymode = .toolbar
    @AppStorage("loggerNoBS") private var loggerNoBS: Bool = true
    
    @AppStorage("showFMInTabs") private var showFMInTabs: Bool = true
    @AppStorage("selectedFMAppsDisplayMode") private var selectedFMAppsDisplayMode: fmAppsDisplayMode = .appName
    @AppStorage("fmRecursiveSearch") private var fmRecursiveSearch: Bool = false
    
    @AppStorage("rcDockUnlimited") private var rcDockUnlimited: Bool = false
    @AppStorage("appLanguage") private var appLanguage: String = AppLanguage.system.rawValue
    
    var body: some View {
        NavigationStack {
            List {
                Section(header: HeaderLabel(text: "Warning", icon: "exclamationmark.triangle")) {
                    PlainAlert(
                        title: "Use at your own risk",
                        icon: "exclamationmark.triangle.fill",
                        text: "Kernel read/write and tweaks can crash, bootloop, or corrupt your device. Back up your data first. Use only on devices you own.",
                        color: .orange
                    )
                }

                Section(header: HeaderLabel(text: "About", icon: "info.circle")) {
                    AppInfoCell()
                    NavigationLink(updater.updateAvailable
                        ? "Update Available (v\(updater.latestVersion ?? ""))"
                        : "Check for Updates", destination: UpdateCheckerView())
                    NavigationLink("Appearance", destination: ThemeView())
                    NavigationLink("Credits", destination: CreditsView())
                    NavigationLink("Licenses", destination: LicenseView())
                }

                Section(header: HeaderLabel(text: "Profile", icon: "arrow.triangle.2.circlepath")) {
                    Button {
                        guard !refreshingProfile else { return }
                        refreshingProfile = true
                        RemoteProfileUpdater.shared.refreshProfile { ok, status in
                            DispatchQueue.main.async {
                                refreshingProfile = false
                                Alertinator.shared.alert(
                                    title: ok ? "Profile refreshed" : "Profile refresh failed",
                                    body: "status=\(status)",
                                    showCancel: false
                                ) {}
                            }
                        }
                    } label: {
                        HStack {
                            Text("Refresh profile")
                            Spacer()
                            if refreshingProfile { ProgressView() }
                        }
                    }
                    .disabled(refreshingProfile)
                }
                
                Section(header: HeaderLabel(text: "Exploit", icon: "ant"), footer: Text("Engine takes effect the next time you run the exploit. Off uses the latest Terminus engine from lara. On uses the older legacy F2 path.")) {
                    Picker("Engine", selection: $legacyExploitEngine) {
                        Text("Terminus (Latest)").tag(false)
                        Text("Legacy F2 (Old)").tag(true)
                    }
                    .pickerStyle(.menu)
                    
                    Picker("", selection: $selectedMethod) {
                        ForEach(method.allCases, id: \.self) { method in
                            Text(L(method.rawValue)).tag(method)
                        }
                    }
                    .pickerStyle(.segmented)
                    
                    NavigationLink("Modify Offsets", destination: OffsetManagementView())
                }
                
                Section(header: HeaderLabel(text: "Restart Shortcut", icon: "power"), footer: Text("The Status Bar reboot popup has a Restart button. It runs the Shortcuts shortcut with exactly this name (same letters, same spaces). Tap Add Restart shortcut: with internet it opens an iCloud shortcut link (one Shut Down action set to Restart) and you tap Add Shortcut. With no internet it uses the signed Restart.shortcut file inside the app instead: pick Shortcuts, then Add Shortcut, or open the Files app > On My iPhone > KernelX and tap Restart.shortcut. You can also make it by hand: new shortcut, add the Shut Down action, change it to Restart, and rename it. iOS asks you to confirm before the phone restarts.")) {
                    TextField("Shortcut name", text: $restartShortcutName)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    Button {
                        addRestartShortcut()
                    } label: {
                        Label("Add Restart shortcut", systemImage: "square.and.arrow.down")
                    }
                    if let restartNotice {
                        Text(restartNotice)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Button {
                        if let url = URL(string: "shortcuts://create-shortcut") {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        Label("Open Shortcuts to make it by hand", systemImage: "arrow.up.forward.app")
                    }
                }

                Section(header: HeaderLabel(text: "File Access", icon: "folder.badge.gearshape"), footer: Text("On (default): every tweak uses the kernel exploit and its sandbox escape for file access. worse_query and hotd0g escapes are skipped. Run the exploit and Initialize System first. Off: the old worse_query / hotd0g routes are allowed as a fallback.")) {
                    Toggle("Use kernel exploit for file access", isOn: $kernelFileAccessOnly)
                }

                Section(header: HeaderLabel(text: "Partial Restore", icon: "arrow.triangle.2.circlepath"), footer: Text("Off: Status Bar and OTA Updates use their direct kernel methods and stay in the Tweaks tab. On: Status Bar, OTA Updates, Disable Thermal, Enable Thermal and Disable Dynamic Island use the partial restore menu and are in the Tools tab. With 'Write with kernel exploit' on (default), partial restore writes the same files through the kernel VFS layer and needs no pairing file or VPN. Off uses the old pairing file + VPN restore. Restart your iPhone manually after applying.")) {
                    Toggle("Use Partial Restore", isOn: $usePartialRestore)
                    Toggle("Write partial restore with kernel exploit", isOn: $partialRestoreUseKernel)
                }

                Section(header: HeaderLabel(text: "Language", icon: "globe"), footer: Text("Changes take effect after restarting KernelX.")) {
                    Picker("Language", selection: $appLanguage) {
                        ForEach(AppLanguage.allCases) { lang in
                            Text(lang.displayName).tag(lang.rawValue)
                        }
                    }
                    .pickerStyle(.menu)
                    .onChange(of: appLanguage) { newValue in
                        AppLanguage.apply(newValue)
                        Alertinator.shared.alert(
                            title: "Language Changed",
                            body: "Restart KernelX to apply the new language.",
                            showCancel: false,
                            actionLabel: "OK"
                        ) {}
                    }
                }
                
                // kernelcache
                Section {
                    if !mgr.hasOffsets {
                        // this does not need to be here any longer, but i'll keep it here anyways.
                        Button {
                            guard !dlingkcache else { return }
                            dlingkcache = true

                            DispatchQueue.global(qos: .userInitiated).async {
                                let fetched = fetchkcache()

                                if fetched {
                                    let dlkc = dlkcache()
                                    DispatchQueue.main.async {
                                        mgr.hasOffsets = dlkc
                                        dlingkcache = false
                                    }
                                    return
                                }

                                DispatchQueue.main.async {
                                    mgr.hasOffsets = false
                                    dlingkcache = false
                                }
                            }
                        } label: {
                            if dlingkcache {
                                HStack {
                                    Text("Fetching Kernelcache...")
                                    Spacer()
                                    ProgressView()
                                }
                            } else {
                                Text("Fetch Kernelcache")
                            }
                        }
                        .disabled(dlingkcache || !mgr.dsready)
                               
                        LabeledContent(content: {
                            Button(action: {
                                showkcachetips.toggle()
                            }) {
                                Image(systemName: "info.circle")
                            }
                        }) {
                            Button("Import Kernelcache", action: {
                                guard !importingkcache else { return }
                                showkcacheimport = true
                            })
                            .disabled(dlingkcache || importingkcache)
                        }
                    } else {
                        Button("Remove Kernelcache", action: {
                            Alertinator.shared.alert(title: "Clear Kernelcache Data?", body: "This will delete all kernelcache data and remove saved offsets. You will have to refetch the data to use KernelX again.", actionLabel: "Confirm", action: {
                                clearKcacheData()
                            })
                        })
                        .foregroundColor(.red)
                    }
                } header: {
                    HeaderLabel(text: "Kernelcache", icon: "cpu")
                } footer: {
                    if (!mgr.hasOffsets && (!mgr.dsready || (!mgr.vfsready && !mgr.sbxready))) {
                        Text("NOTE: You will have to click \"Run Exploit\" before you can fetch kernelcache.\n\nDeleting and refetching kernelcache may fix some issues. Try doing this before opening a GitHub issue or asking for support in our [Discord](https://discord.gg/gw8PcRF3Jr) server.")
                    } else {
                        Text("Deleting and refetching kernelcache may fix some issues. Try doing this before opening a GitHub issue or asking for support in our [Discord](https://discord.gg/gw8PcRF3Jr) server.")
                    }
                }
                
                // tips
                if showkcachetips {
                    Section {
                        VStack(alignment: .leading, spacing: 0) {
                            Text("How to obtain a kernelcache (macOS)")
                                .font(.footnote.weight(.semibold))
                                .foregroundColor(.primary)
                            
                            Text("1. Download the IPSW tool for your device.")
                            Link("https://github.com/blacktop/ipsw/releases",
                                 destination: URL(string: "https://github.com/blacktop/ipsw/releases")!)
                            
                            Text("2. Extract the archive.")
                            Text("3. Open Terminal.")
                            Text("4. Navigate to the extracted folder:")
                            Text("cd /path/to/ipsw_3.1.671_something_something/")
                                .font(.system(.caption2, design: .monospaced))
                                .textSelection(.enabled)
                                .foregroundColor(.primary)
                            
                            Text("5. Extract the kernel:")
                            Text("./ipsw extract --kernel [drag your ipsw here]")
                                .font(.system(.caption2, design: .monospaced))
                                .textSelection(.enabled)
                                .foregroundColor(.primary)
                            
                            Text("6. Get the kernelcache file.")
                            Text("7. Transfer the kernelcache to your iCloud or iPhone.")
                            Text("8. Tap the button above and select the kernelcache, for example kernelcache.release.iPhone14,3.")
                        }
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.vertical, 4)
                    }
                }
                
                Section(header: HeaderLabel(text: "App", icon: "gearshape"), footer: Text("If keep alive is enabled, the app will continue running even if it is minimized.")) {
                    Toggle("Keep Alive", isOn: $keepAlive)
                        .onChange(of: keepAlive) { _ in
                            if keepAlive {
                                if !kaenabled { toggleka() }
                            } else {
                                if kaenabled { toggleka() }
                            }
                        }
                    Toggle("Disable Log Dividers", isOn: $loggerNoBS)
                    Picker("Logs Display", selection: $selectedlogdisplaymode) {
                        ForEach(logsdisplaymode.allCases, id: \.self) { mode in
                            Text(L(mode.rawValue)).tag(mode)
                        }
                    }
                    .pickerStyle(.menu)
                }
                
                Section(header: HeaderLabel(text: "File Manager", icon: "folder"), footer: Text("Display Mode lets you change the way app folders get displayed in the file manager.")) {
                    Picker("Display Mode", selection: $selectedFMAppsDisplayMode) {
                        ForEach(fmAppsDisplayMode.allCases, id: \.self) { mode in
                            Text(L(mode.rawValue)).tag(mode)
                        }
                    }
                    .pickerStyle(.menu)
                    Toggle("Recursive Search in File Manager", isOn: $fmRecursiveSearch)
                    Toggle("Show File Manager in Tabs", isOn: $showFMInTabs)
                }
                
                #if !DISABLE_REMOTECALL
                Section(header: HeaderLabel(text: "RemoteCall", icon: "syringe")) {
                    Toggle("Stash KRW primitives", isOn: $stashKRW)
                        .onChange(of: stashKRW) { enabled in
                            if enabled && isIOS16() {
                                Alertinator.shared.alert(
                                    title: "iOS 16 Warning",
                                    body: "Saving KRW on iOS 16 is currently unstable. If it fails, manually stash KRW a few more times."
                                )
                            }
                        }
                    if isIOS16() {
                        Toggle("Keep SpringBoard RemoteCall alive in background", isOn: $keepSpringBoardRemoteCallAliveIOS16)
                        Text("Warning: If KernelX exits while RemoteCall is active, SpringBoard may respring.")
                            .font(.footnote.weight(.semibold))
                            .foregroundColor(.red)

                        Button {
                            guard !stashingKRWNow else { return }
                            stashingKRWNow = true
                            mgr.stashKRWToLaunchd { success in
                                stashingKRWNow = false
                                if success {
                                    Alertinator.shared.alert(
                                        title: "KRW Stashed",
                                        body: "KRW primitives were successfully stashed to launchd."
                                    )
                                } else {
                                    let error = mgr.rcLastError ?? "Please try manually stashing KRW a few more times."
                                    Alertinator.shared.alert(
                                        title: "Failed to Stash KRW",
                                        body: error
                                    )
                                }
                            }
                        } label: {
                            if stashingKRWNow {
                                HStack {
                                    Text("Stashing KRW to launchd...")
                                    Spacer()
                                    ProgressView()
                                }
                            } else {
                                Text("Stash KRW to launchd now")
                            }
                        }
                        .disabled(!mgr.dsready || mgr.rcrunning || stashingKRWNow)
                    }
                    Toggle("Allow >10 dock icons", isOn: $rcDockUnlimited)
                }
                #endif
            }
            .kxThemedList()
            .tint(theme.accent)
            .navigationTitle("Settings")
            .fileImporter(isPresented: $showkcacheimport, allowedContentTypes: [.data], allowsMultipleSelection: false) { result in
                switch result {
                case .success(let urls):
                    guard let url = urls.first else { return }
                    importingkcache = true
                    DispatchQueue.global(qos: .userInitiated).async {
                        var ok = false
                        let shouldStopAccess = url.startAccessingSecurityScopedResource()
                        defer {
                            if shouldStopAccess {
                                url.stopAccessingSecurityScopedResource()
                            }
                        }
                        let fm = FileManager.default
                        if let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first {
                            let dest = docs.appendingPathComponent("kernelcache")
                            do {
                                if fm.fileExists(atPath: dest.path) {
                                    try fm.removeItem(at: dest)
                                }
                                try fm.copyItem(at: url, to: dest)
                                ok = dlkcache()
                            } catch {
                                print("failed to import kernelcache: \(error)")
                                ok = false
                            }
                        }
                        DispatchQueue.main.async {
                            mgr.hasOffsets = ok
                            importingkcache = false
                        }
                    }
                case .failure:
                    break
                }
            }
        }
    }
    
    private func clearKcacheData() {
        let fm = FileManager.default
        
        UserDefaults.standard.removeObject(forKey: "lara.kernelcache_path")
        UserDefaults.standard.removeObject(forKey: "lara.kernelcache_size")
        
        let docsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let kernelcacheDocPath = docsPath.appendingPathComponent("kernelcache")
        
        do {
            if fm.fileExists(atPath: kernelcacheDocPath.path) {
                try fm.removeItem(at: kernelcacheDocPath)
                mgr.logmsg("Deleted kernelcache from Documents")
            }
        } catch {
            mgr.logmsg("Failed to delete kernelcache: \(error.localizedDescription)")
        }
        
        let tempPath = NSTemporaryDirectory()
        let tempFiles = ["kernelcache.release.ipad", "kernelcache.release.iphone", "kernelcache.release.ipad3", "kernelcache.release.iphone14,3"]
        
        for file in tempFiles {
            let path = tempPath + file
            do {
                if fm.fileExists(atPath: path) {
                    try fm.removeItem(atPath: path)
                    mgr.logmsg("Deleted temp kernelcache: \(file)")
                }
            } catch {
                mgr.logmsg("Failed to delete \(file): \(error.localizedDescription)")
            }
        }
        
        mgr.logmsg("Kernelcache data cleared")
        mgr.hasOffsets = false
    }

    /// Adds the Restart shortcut. Online: opens the iCloud shortcut
    /// link (shortcuts://import-shortcut, name from Settings).
    /// Offline (no answer from icloud.com): falls back to the signed
    /// Restart.shortcut bundled in the app and shows the system
    /// Open In menu for it.
    private func addRestartShortcut() {
        let trimmed = restartShortcutName.trimmingCharacters(in: .whitespacesAndNewlines)
        let shortcutName = trimmed.isEmpty ? "Restart" : trimmed
        restartNotice = "Checking internet…"
        var request = URLRequest(url: URL(string: "https://www.icloud.com")!)
        request.httpMethod = "HEAD"
        request.timeoutInterval = 3
        request.cachePolicy = .reloadIgnoringLocalCacheData
        URLSession.shared.dataTask(with: request) { _, response, _ in
            let online = (response as? HTTPURLResponse) != nil
            DispatchQueue.main.async {
                if online {
                    var comps = URLComponents()
                    comps.scheme = "shortcuts"
                    comps.host = "import-shortcut"
                    comps.queryItems = [
                        URLQueryItem(name: "url", value: "https://www.icloud.com/shortcuts/9cad587012f54e668987f2056a15b325"),
                        URLQueryItem(name: "name", value: shortcutName)
                    ]
                    if let url = comps.url {
                        restartNotice = "Opening Shortcuts. Tap Add Shortcut there."
                        UIApplication.shared.open(url)
                    } else {
                        restartNotice = "Could not open Shortcuts."
                    }
                } else if let fileURL = ShortcutFileInstaller.shared.installInDocuments() {
                    restartNotice = "No internet. Using the Restart.shortcut file inside the app: pick Shortcuts, then Add Shortcut."
                    ShortcutFileInstaller.shared.openInMenu(for: fileURL)
                } else {
                    restartNotice = "No internet, and the Restart.shortcut file inside the app is missing."
                }
            }
        }.resume()
    }
}
