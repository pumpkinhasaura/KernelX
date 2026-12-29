//
//  HidePageDotsView.swift
//  KernelX — Cyanide Home/SpringBoard port (AGPL-3.0, kolbicz/Cyanide)
//

import SwiftUI

struct HidePageDotsView: View {
    @ObservedObject var mgr: laramgr
    @State private var running = false
    @State private var status = ""

    var body: some View {
        List {
            Section(header: HeaderLabel(text: "Hide Page Dots", icon: "circle.grid.3x3"),
                    footer: Text("Removes the dots on the Home Screen. You can still swipe quickly across them to change pages. Takes effect until the next respring; Restore shows them again.")) {
                CyanideHomeRunButton(title: "Hide Page Dots", systemImage: "eye.slash",
                                     disabled: !mgr.rcready, running: running) {
                    apply()
                }
                CyanideHomeRunButton(title: "Restore Page Dots", systemImage: "arrow.uturn.backward",
                                     disabled: !mgr.rcready, running: running) {
                    undo()
                }
            }
            CyanideHomeStatusBanner(text: status)
        }
        .navigationTitle("Hide Page Dots")
        .onAppear { CyanideHomeRuntime.bootstrap() }
    }

    private func apply() {
        running = true
        status = L("Hiding the page dots…")
        CyanideHomeRuntime.runSpringBoard(mgr, name: "Hide Page Dots") {
            ch_hide_page_dots()
        } completion: { ok in
            running = false
            status = ok ? L("Page dots hidden.")
                        : L("Hide Page Dots failed. Check the log.")
        }
    }

    private func undo() {
        running = true
        status = L("Restoring the page dots…")
        CyanideHomeRuntime.runSpringBoard(mgr, name: "Restore Page Dots") {
            let ok = ch_tweak_undo_i(8)
            _ = ch_restore_page_dots_visibility()
            return ok
        } completion: { ok in
            running = false
            status = ok ? L("Page dots restored.")
                        : L("Restore failed. Check the log.")
        }
    }
}
