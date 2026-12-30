//
//  StatusBarHubView.swift
//  KernelX
//
//  Status Bar hub: the existing Status Bar customization page plus the
//  Cyanide status bar tweaks (Carrier Alias, StatBar, NSBar, NiceBar Lite).
//

import SwiftUI
import TweaksKit

struct StatusBarHubView: View {
    @ObservedObject var mgr: laramgr

    var body: some View {
        List {
            Section(header: HeaderLabel(text: "Status Bar", icon: "antenna.radiowaves.left.and.right")) {
                NavigationLink("Status Bar", destination: KXStatusBarScreen())
                NavigationLink("Carrier Alias", destination: CarrierAliasView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("StatBar", destination: StatBarView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("NSBar", destination: NSBarView(mgr: mgr))
                    .disabled(!mgr.rcready)
                NavigationLink("NiceBar Lite", destination: NiceBarLiteView(mgr: mgr))
                    .disabled(!mgr.rcready)
            }
        }
        .navigationTitle("Status Bar")
        .onAppear { cySyncVarRW(mgr) }
        .onChange(of: mgr.sbxready) { _ in cySyncVarRW(mgr) }
        .onChange(of: mgr.vfsready) { _ in cySyncVarRW(mgr) }
    }
}
