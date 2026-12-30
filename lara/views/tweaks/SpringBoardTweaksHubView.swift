//
//  SpringBoardTweaksHubView.swift
//  KernelX
//
//  One SpringBoard Tweaks hub. Combines the Facet SpringBoard Tweaks page,
//  Passcode Themes (Facet), Screen Resolution, Lock Screen Footnote,
//  RemoteCall Customizer, Glass Control, SpringBoard Customizer,
//  MobileGestalt, Fluidity, Cylinder and all Cyanide Home / SpringBoard /
//  Lock Screen / System tweaks. Carrier Alias and the status bar overlays
//  live in the Status Bar hub.
//

import SwiftUI
import TweaksKit

struct SpringBoardTweaksHubView: View {
    @ObservedObject var mgr: laramgr

    var body: some View {
        List {
            Section(header: HeaderLabel(text: "SpringBoard", icon: "house")) {
                NavigationLink("SpringBoard Tweaks", destination: KXSpringBoardTweaksScreen())
                NavigationLink("SpringBoard Customizer", destination: SpringBoardView(mgr: mgr))
                    .disabled(!mgr.vfsready)
                NavigationLink("RemoteCall Customizer", destination: RemoteView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("Glass Control (Glasser)", destination: GlassControlView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("Passcode Themes", destination: KXPasscodeThemesScreen())
                NavigationLink("Screen Resolution", destination: KXResolutionScreen())
                NavigationLink("Lock Screen Footnote", destination: KXFootnoteScreen())
                NavigationLink("MobileGestalt", destination: GestaltView(mgr: mgr))
                    .disabled(!mgr.sbxready)
                NavigationLink("Fluidity", destination: FluidityTweakView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("Cylinder", destination: CylinderTweaksView(mgr: mgr))
                    .disabled(!mgr.rcready)
            }

            Section(header: HeaderLabel(text: "Home Screen", icon: "square.grid.3x3")) {
                NavigationLink("Home Layout Extras", destination: HomeLayoutExtrasView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("Hide Home Bar", destination: HideHomeBarView(mgr: mgr))
                    .disabled(!mgr.vfsready && !mgr.sbxready)
                NavigationLink("SBCustomizer Extras", destination: SBCustomizerExtrasView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("Hide Dock Background", destination: HideDockBackgroundView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("Hide Page Dots", destination: HidePageDotsView(mgr: mgr))
                    .disabled(!mgr.rcready)
            }

            Section(header: HeaderLabel(text: "SpringBoard (Cyanide)", icon: "square.grid.3x3")) {
                NavigationLink("Axon Lite", destination: AxonLiteView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("App Switcher Grid", destination: AppSwitcherGridView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("iPad Dock (App Library)", destination: FloatingDockView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("SpringBoard Tools", destination: SpringBoardToolsView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("Switcher Auto-Close", destination: SwitcherAutoCloseView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("Gravity Lite", destination: GravityLiteView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("Drag Coefficient", destination: DragCoefficientView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("CarPlay without Siri", destination: CarPlayWithoutSiriView(mgr: mgr))
                    .disabled(!mgr.dsready)
            }

            Section(header: HeaderLabel(text: "Lock Screen", icon: "lock")) {
                NavigationLink("Lock Screen Duration", destination: LockScreenDurationView(mgr: mgr))
                    .disabled(!mgr.rcready && !mgr.vfsready && !mgr.sbxready)
                NavigationLink("Double-Tap to Lock", destination: DoubleTapToLockView(mgr: mgr))
                    .disabled(!mgr.rcready)
            }

            Section(header: HeaderLabel(text: "Animation & App Library", icon: "sparkles")) {
                NavigationLink("Disable App Library", destination: DisableAppLibraryView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("Disable Icon Fly-In", destination: DisableIconFlyInView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("Hide New App Dots", destination: HideNewAppDotsView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("Zero Wake Animation", destination: ZeroWakeAnimationView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("Zero Backlight Fade", destination: ZeroBacklightFadeView(mgr: mgr))
                    .disabled(!mgr.rcready)
            }

            Section(header: HeaderLabel(text: "SpringBoard Extras", icon: "wrench.and.screwdriver")) {
                NavigationLink("Locked App Previews", destination: LockedPreviewsView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("Silent Automations", destination: SilentAutomationsView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("Kill All Apps", destination: KillAllAppsView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("LiveWP", destination: LiveWPView(mgr: mgr))
                    .disabled(!mgr.rcready)
            }

            Section(header: HeaderLabel(text: "System", icon: "gear")) {
                NavigationLink("Powercuff", destination: PowercuffView(mgr: mgr))
                    .disabled(!mgr.dsready)
                NavigationLink("Location Simulator", destination: LocationSimulatorView(mgr: mgr))
                    .disabled(!mgr.dsready)
                NavigationLink("Location Services", destination: LocationServicesView(mgr: mgr))
                    .disabled(!mgr.dsready)
                NavigationLink("Watch Pairing Override", destination: WatchPairingOverrideView(mgr: mgr))
                    .disabled(!mgr.sbxready)
                NavigationLink("Call Recording Sound", destination: CallRecordingSoundView(mgr: mgr))
                    .disabled(!mgr.sbxready)
                NavigationLink("OTA Updates (Extras)", destination: OTAExtrasView(mgr: mgr))
                    .disabled(!mgr.sbxready && !mgr.vfsready)
                NavigationLink("Preference Switches", destination: PreferenceSwitchesView(mgr: mgr))
                    .disabled(!mgr.sbxready && !mgr.vfsready)
                NavigationLink("Supervision", destination: SupervisionView(mgr: mgr))
                    .disabled(!mgr.sbxready)
                NavigationLink("MobileGestalt Extras", destination: MobileGestaltExtrasView(mgr: mgr))
                    .disabled(!mgr.sbxready)
            }

            Section(header: HeaderLabel(text: "Experimental / Beta", icon: "flask")) {
                NavigationLink("Dynamic Stage Lite", destination: DynamicStageLiteView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("FastLockX Lite", destination: FastLockXLiteView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("Stage Strip", destination: StageStripView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("Font Patcher", destination: FontPatcherView(mgr: mgr))
                    .disabled(!mgr.sbxready && !mgr.vfsready)
                NavigationLink("Tendies Wallpapers", destination: TendiesView(mgr: mgr))
                    .disabled(!mgr.sbxready)
            }
        }
        .navigationTitle("SpringBoard Tweaks")
        .onAppear {
            CyanideHomeRuntime.bootstrap()
            cySyncVarRW(mgr)
        }
        .onChange(of: mgr.sbxready) { _ in cySyncVarRW(mgr) }
        .onChange(of: mgr.vfsready) { _ in cySyncVarRW(mgr) }
    }
}
