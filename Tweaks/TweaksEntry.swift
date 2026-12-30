import SwiftUI

// MARK: - KernelX integrated feature screens
//
// KernelX does not present Tweaks as a second app (its own tab bar,
// welcome gate and sandbox setup). Instead lara's Tweaks tab pushes these
// individual feature pages onto lara's own navigation stack, so every
// Tweaks feature is a normal lara row. Each wrapper injects the shared
// language store the Tweaks pages expect, and the feature itself runs
// on lara's kernel exploit (the host sandbox escape) rather than
// Tweaks' own worse_query/hotd0g grant path.

/// Root overlay for Tweaks pages that trigger a respring through
/// RespringCenter (Status Bar, PosterBoard, Lock Screen Footnote, ...).
/// Mounted once by the host app so those pages can respring without the old
/// Tweaks RootView.
public struct KXTweaksOverlay: View {
    @StateObject private var respringCenter = RespringCenter.shared
    @StateObject private var langStore = WTLangStore.shared

    public init() {}

    public var body: some View {
        Group {
            if respringCenter.show {
                ZStack {
                    RespringView()
                        .brightness(-1.0)
                        .ignoresSafeArea()

                    if respringCenter.canDismiss {
                        VStack {
                            Spacer()
                            Text(langStore.tr("Respring did not trigger on this device."))
                                .font(.footnote)
                                .foregroundStyle(.white)
                            Button(langStore.tr("Close - reboot manually instead")) {
                                respringCenter.dismiss()
                            }
                            .buttonStyle(.borderedProminent)
                            .padding(.bottom, 40)
                        }
                    }
                }
            }
        }
    }
}

/// Injects the shared language store into a Tweaks feature page.
private struct KXTweaksScreen<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .environmentObject(WTLangStore.shared)
    }
}

// MARK: Look & feel

public struct KXIconPackScreen: View {
    public init() {}
    public var body: some View { KXTweaksScreen { IconPackView() } }
}

public struct KXStatusBarScreen: View {
    public init() {}
    public var body: some View { KXTweaksScreen { WTStatusBarView() } }
}

public struct KXSpringBoardAppearanceScreen: View {
    public init() {}
    public var body: some View { KXTweaksScreen { WTAppearanceTweaksView() } }
}

public struct KXSpringBoardTweaksScreen: View {
    public init() {}
    public var body: some View { KXTweaksScreen { WTSpringBoardView() } }
}

public struct KXPasscodeThemesScreen: View {
    public init() {}
    public var body: some View { KXTweaksScreen { FacetPasscodeThemesView() } }
}

public struct KXResolutionScreen: View {
    public init() {}
    public var body: some View { KXTweaksScreen { WTResolutionView() } }
}

public struct KXPosterBoardScreen: View {
    public init() {}
    public var body: some View { KXTweaksScreen { PosterBoardView() } }
}

public struct KXFootnoteScreen: View {
    public init() {}
    public var body: some View { KXTweaksScreen { FootnoteView() } }
}

// MARK: App data & cleanup

public struct KXAppDataScreen: View {
    public init() {}
    public var body: some View { KXTweaksScreen { AppDataView() } }
}

public struct KXCacheCleanerScreen: View {
    public init() {}
    public var body: some View { KXTweaksScreen { CacheCleanerView() } }
}

public struct KXAdBlockerScreen: View {
    public init() {}
    public var body: some View { KXTweaksScreen { AdCacheBlockerView() } }
}

public struct KXVoiceMemosScreen: View {
    public init() {}
    public var body: some View { KXTweaksScreen { VoiceMemosAIView() } }
}

public struct KXDaemonsScreen: View {
    public init() {}
    public var body: some View { KXTweaksScreen { DaemonsView() } }
}

public struct KXSaveVaultScreen: View {
    public init() {}
    public var body: some View { KXTweaksScreen { SaveVaultView() } }
}

// MARK: Backup, pairing & diagnostics

public struct KXMGSnapshotsScreen: View {
    public init() {}
    public var body: some View {
        KXTweaksScreen {
            BackupView(manager: GestaltManager.shared)
                .onAppear { GestaltManager.shared.load() }
        }
    }
}

public struct KXExtraKeysScreen: View {
    public init() {}
    public var body: some View {
        KXTweaksScreen {
            CacheExtraView(manager: GestaltManager.shared)
                .onAppear { GestaltManager.shared.load() }
        }
    }
}

public struct KXAirliftScreen: View {
    public init() {}
    public var body: some View { KXTweaksScreen { AirliftView() } }
}

public struct KXPairingScreen: View {
    public init() {}
    public var body: some View { KXTweaksScreen { PairingView() } }
}

public struct KXWiFiShareScreen: View {
    public init() {}
    public var body: some View { KXTweaksScreen { WiFiShareView() } }
}

public struct KXDisableOTAScreen: View {
    public init() {}
    public var body: some View { KXTweaksScreen { DisableOTAView() } }
}

public struct KXDisableThermalScreen: View {
    public init() {}
    public var body: some View { KXTweaksScreen { DisableThermalView() } }
}

public struct KXEnableThermalScreen: View {
    public init() {}
    public var body: some View { KXTweaksScreen { EnableThermalView() } }
}

public struct KXDisableDynamicIslandScreen: View {
    public init() {}
    public var body: some View { KXTweaksScreen { DisableDynamicIslandView() } }
}

public struct KXBatteryScreen: View {
    public init() {}
    public var body: some View { KXTweaksScreen { BatteryDiagnosticsView() } }
}

public struct KXCrashScreen: View {
    public init() {}
    public var body: some View { KXTweaksScreen { CrashDiagnosticsView() } }
}
