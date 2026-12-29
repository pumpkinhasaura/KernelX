//
//  HideDockBackgroundView.swift
//  KernelX — Cyanide Home/SpringBoard port (AGPL-3.0, kolbicz/Cyanide)
//

import SwiftUI

struct HideDockBackgroundView: View {
    @ObservedObject var mgr: laramgr
    @State private var running = false
    @State private var status = ""

    var body: some View {
        List {
            Section(header: HeaderLabel(text: "Hide Dock Background", icon: "dock.rectangle"),
                    footer: Text("Removes the glass behind the Dock icons and keeps the icons. Works with five Dock icons. Takes effect until the next respring; Restore puts the glass back.")) {
                CyanideHomeRunButton(title: "Hide Dock Background", systemImage: "eye.slash",
                                     disabled: !mgr.rcready, running: running) {
                    apply()
                }
                CyanideHomeRunButton(title: "Restore Dock Glass", systemImage: "arrow.uturn.backward",
                                     disabled: !mgr.rcready, running: running) {
                    undo()
                }
            }
            CyanideHomeStatusBanner(text: status)
        }
        .navigationTitle("Hide Dock Background")
        .onAppear { CyanideHomeRuntime.bootstrap() }
    }

    private func apply() {
        running = true
        status = L("Hiding the Dock background…")
        CyanideHomeRuntime.runSpringBoard(mgr, name: "Hide Dock Background") {
            ch_hide_dock_background()
        } completion: { ok in
            running = false
            status = ok ? L("Dock background hidden.")
                        : L("Hide Dock Background failed. Check the log.")
        }
    }

    private func undo() {
        running = true
        status = L("Restoring the Dock glass…")
        CyanideHomeRuntime.runSpringBoard(mgr, name: "Restore Dock Glass") {
            let ok = ch_tweak_undo_i(7)
            _ = ch_restore_dock_background_glass()
            return ok
        } completion: { ok in
            running = false
            status = ok ? L("Dock glass restored.")
                        : L("Restore failed. Check the log.")
        }
    }
}
