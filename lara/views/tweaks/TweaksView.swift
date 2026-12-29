//
//  TweaksView.swift
//  KernelX
//
//  Created by lunginspector on 5/3/26.
//

import SwiftUI
import TweaksKit

struct TweaksView: View {
    @AppStorage("logsdisplaymode") private var selectedlogsdisplaymode: logsdisplaymode = .toolbar
    @AppStorage("kx.usePartialRestore") private var usePartialRestore = false

    /// Status Bar uses the archive route on iOS 27+. With Partial
    /// Restore ON it moves to the Tools tab (no kernel r/w needed).
    private var statusBarInTools: Bool {
        usePartialRestore && ProcessInfo.processInfo.isOperatingSystemAtLeast(
            OperatingSystemVersion(majorVersion: 27, minorVersion: 0, patchVersion: 0))
    }
    @ObservedObject var mgr: laramgr
    @ObservedObject private var theme = AppTheme.shared
    
    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink("Icons", destination: KXIconPackScreen())
                    if !statusBarInTools {
                        NavigationLink("Status Bar", destination: KXStatusBarScreen())
                    }
                    NavigationLink("SpringBoard Appearance", destination: KXSpringBoardAppearanceScreen())
                    NavigationLink("SpringBoard Tweaks", destination: KXSpringBoardTweaksScreen())
                    NavigationLink("Screen Resolution", destination: KXResolutionScreen())
                    NavigationLink("PosterBoard", destination: KXPosterBoardScreen())
                    NavigationLink("Lock Screen Footnote", destination: KXFootnoteScreen())
                } header: {
                    HeaderLabel(text: "Look & Feel", icon: "paintbrush.pointed")
                } footer: {
                    if !mgr.sbxready {
                        Text("These features use KernelX's sandbox escape. On the KernelX tab, tap Initialize System first.")
                    }
                }

                Section(header: HeaderLabel(text: "Feature Flags", icon: "flag")) {
                    NavigationLink("Feature Flags", destination: FeatureFlagsView())
                }

                Section {
                    NavigationLink("TweakCore", destination: TweakCoreView())
                } header: {
                    HeaderLabel(text: "TweakCore", icon: "shippingbox")
                } footer: {
                    Text("Rootless .deb package manager with tweak injection. TweakCore runs its own Terminus exploit and watcher session.")
                }

                Section(header: HeaderLabel(text: "App Data & Cleanup", icon: "internaldrive")) {
                    NavigationLink("App Data", destination: KXAppDataScreen())
                    NavigationLink("Cache Data Cleaner", destination: KXCacheCleanerScreen())
                    NavigationLink("Splash Ad Cache Lock", destination: KXAdBlockerScreen())
                    NavigationLink("Voice Memos & AI Cache", destination: KXVoiceMemosScreen())
                    NavigationLink("Save Vault", destination: KXSaveVaultScreen())
                }

                Section(header: HeaderLabel(text: "Backup & Transfer", icon: "externaldrive.badge.timemachine")) {
                    NavigationLink("MobileGestalt Snapshots", destination: KXMGSnapshotsScreen())
                    NavigationLink("MobileGestalt Extra Keys", destination: KXExtraKeysScreen())
                    NavigationLink("Battery & Thermal", destination: KXBatteryScreen())
                    NavigationLink("Crash Diagnostics", destination: KXCrashScreen())
                }

                Section(header: HeaderLabel(text: "SpringBoard", icon: "house")) {
                    NavigationLink("RemoteCall Customizer", destination: RemoteView(mgr: mgr))
                        .disabled(!mgr.rcready)
                    NavigationLink("Liquid Glass", destination: LiquidGlassView())
                        .disabled(!mgr.vfsready)
                    NavigationLink("SpringBoard Customizer", destination: SpringBoardView(mgr: mgr))
                        .disabled(!mgr.vfsready)
                    NavigationLink("Fluidity", destination: FluidityTweakView(mgr: mgr))
                        .disabled(!mgr.rcready)
                    NavigationLink(destination: CylinderTweaksView(mgr: mgr)) {
                        HStack {
                            Text(L("Cylinder"))
                            Spacer()
                            Text(L("NOT WORKING"))
                                .font(.caption2)
                                .fontWeight(.semibold)
                                .foregroundColor(.orange)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.orange.opacity(0.12))
                                .clipShape(Capsule())
                        }
                    }
                    .disabled(!mgr.dsready)
                }

                Section(header: HeaderLabel(text: "Lock Screen", icon: "lock")) {
                    NavigationLink("Passcode Theme", destination: PasscodeView(mgr: mgr))
                        .disabled(!mgr.sbxready)
                }

                Section(header: HeaderLabel(text: "Apps", icon: "app")) {
                    NavigationLink("Card Overwrite", destination: CardView())
                        .disabled(!mgr.vfsready)
                    NavigationLink("App Decrypt", destination: DecryptView())
                        .disabled(!mgr.sbxready)
                    NavigationLink("3 App Bypass", destination: AppsView())
                        .disabled(!mgr.sbxready)
                    NavigationLink("Unblacklist", destination: WhitelistView())
                        .disabled(!mgr.sbxready)
                    NavigationLink("JIT Enabler", destination: JitView())
                        .disabled(!mgr.sbxready)
                }

                Section(header: HeaderLabel(text: "User Interface", icon: "eye")) {
                    NavigationLink("dirtyZero", destination: dirtyZeroView())
                        .disabled(!mgr.vfsready)
                    NavigationLink("Show Hidden Icons", destination: ShowHiddenIconsView(mgr: mgr))
                        .disabled(!mgr.sbxready && !mgr.vfsready)
                    NavigationLink("MobileGestalt", destination: GestaltView(mgr: mgr))
                        .disabled(!mgr.sbxready)
                    NavigationLink("Font Overwrite", destination: FontPicker(mgr: mgr))
                        .disabled(!mgr.vfsready)
                    NavigationLink("SystemColor Patcher", destination: SystemColor(mgr: mgr))
                        .disabled(!mgr.sbxready || !mgr.vfsready)
                }

                Section(header: HeaderLabel(text: "System", icon: "gear")) {
                    NavigationLink("VarClean", destination: VarCleanView())
                        .disabled(!mgr.sbxready)
                    NavigationLink("Custom Overwrite", destination: CustomView(mgr: mgr))
                        .disabled(!mgr.vfsready)
                    if !usePartialRestore {
                        NavigationLink("OTA Updates", destination: OTAView(mgr: mgr))
                    }
                    NavigationLink("Screen Time", destination: ScreenTimeView(mgr: mgr))
                }

                Section(header: HeaderLabel(text: "Cyanide Ports", icon: "shippingbox")) {
                    NavigationLink("Home / SpringBoard / Lock Screen", destination: CyanideHomeTweaksView(mgr: mgr))
                        .disabled(!mgr.dsready)
                    NavigationLink("Status / Theming / System", destination: CyanideStatusHubView(mgr: mgr))
                        .disabled(!mgr.dsready)
                    NavigationLink("Tools & JS Tweaks", destination: CyanideToolsView())
                        .disabled(!mgr.dsready)
                }

                Section(header: HeaderLabel(text: "Broken", icon: "exclamationmark.triangle.fill")) {
                    NavigationLink("DarkBoard", destination: DarkBoardView())
                        .disabled(true)
                }

                NavigationLink("Extra Tools", destination: ToolsView())
            }
            .disabled(!mgr.dsready)
            .kxThemedList()
            .tint(theme.accent)
            .navigationTitle("Tweaks")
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
