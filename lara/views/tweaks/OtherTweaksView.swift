//
//  OtherTweaksView.swift
//  KernelX
//
//  Tools that work WITHOUT the kernel exploit.
//  Tweaks that use the kernel exploit are in the Tweaks tab (ant icon).
//

import SwiftUI
import TweaksKit

struct OtherTweaksView: View {
    @AppStorage("logsdisplaymode") private var selectedlogsdisplaymode: logsdisplaymode = .toolbar
    @AppStorage("kx.usePartialRestore") private var usePartialRestore = false
    @ObservedObject var mgr: laramgr
    @ObservedObject private var theme = AppTheme.shared

    /// Status Bar uses partial restore on iOS 27+ when the setting is
    /// ON in Settings → Partial Restore; it then lives in this tab.
    private var statusBarInTools: Bool {
        usePartialRestore && ProcessInfo.processInfo.isOperatingSystemAtLeast(
            OperatingSystemVersion(majorVersion: 27, minorVersion: 0, patchVersion: 0))
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if statusBarInTools {
                        NavigationLink("Status Bar", destination: KXStatusBarScreen())
                    }
                    if usePartialRestore {
                        NavigationLink("OTA Updates", destination: KXDisableOTAScreen())
                        NavigationLink("Disable Thermal", destination: KXDisableThermalScreen())
                        NavigationLink("Enable Thermal", destination: KXEnableThermalScreen())
                        NavigationLink("Disable Dynamic Island", destination: KXDisableDynamicIslandScreen())
                    }
                    NavigationLink("Daemons", destination: KXDaemonsScreen())
                } header: {
                    HeaderLabel(text: "Partial Restore", icon: "arrow.triangle.2.circlepath")
                } footer: {
                    Text("These tweaks use partial restore: a pairing file and a VPN tunnel, no kernel exploit. Restart your iPhone manually after applying.")
                }

                Section {
                    NavigationLink("Pairing File", destination: KXPairingScreen())
                    NavigationLink("Wi-Fi File Sharing", destination: KXWiFiShareScreen())
                } header: {
                    HeaderLabel(text: "Setup", icon: "link")
                } footer: {
                    Text("These tools work without the kernel exploit. Airlift needs a pairing file. Wi-Fi File Sharing shares this app's Documents folder only.")
                }

                Section(header: HeaderLabel(text: "Airlift", icon: "airplane")) {
                    NavigationLink("Airlift", destination: KXAirliftScreen())
                }
            }
            .kxThemedList()
            .tint(theme.accent)
            .navigationTitle("Tools")
            .toolbar {
                if selectedlogsdisplaymode == .toolbar {
                    Button(action: {
                        mgr.showLogs.toggle()
                    }) {
                        Image(systemName: "terminal")
                    }
                }
            }
        }
    }
}
