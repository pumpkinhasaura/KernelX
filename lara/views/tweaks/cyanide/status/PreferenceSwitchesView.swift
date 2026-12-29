//
//  PreferenceSwitchesView.swift
//  KernelX — Cyanide port (AGPL-3.0, kolbicz/Cyanide)
//
//  On/off settings iOS 27 already has but doesn't show: Parallax and the
//  AirDrop time limit. Each is one value in a preference file, so no
//  SpringBoard session or kernel read/write is needed.
//  Setting names from Facet (GPL-3.0, huami1314/Facet) and Nugget (leminlimez/Nugget).
//

import SwiftUI

struct PreferenceSwitchesView: View {
    @ObservedObject var mgr: laramgr
    @State private var noParallax = false
    @State private var noAirDropLimit = false
    @State private var busy = false
    @State private var status = ""

    private let globalPrefs = "/private/var/mobile/Library/Preferences/.GlobalPreferences.plist"
    private let springBoardPrefs = "/private/var/mobile/Library/Preferences/com.apple.springboard.plist"
    private let sharingPrefs = "/private/var/mobile/Library/Preferences/com.apple.sharingd.plist"
    private let parallaxKey = "SBDisableParallax"
    private let airDropKey = "OverrideTimeLimitEveryoneMode"

    private var canWrite: Bool { mgr.vfsready || mgr.sbxready }

    var body: some View {
        List {
            Section(header: HeaderLabel(text: "Display", icon: "sparkles"),
                    footer: Text("Stops the wallpaper and icons from moving when you tilt the iPhone. Takes effect after a respring.")) {
                Toggle("Parallax", isOn: Binding(
                    get: { noParallax },
                    set: { setSwitch(key: parallaxKey, enabled: $0) }
                ))
                .disabled(busy || !canWrite)
            }

            Section(header: HeaderLabel(text: "AirDrop", icon: "airplayaudio"),
                    footer: Text("Removes the 10-minute limit for AirDrop to Everyone. Takes effect right away.")) {
                Toggle("AirDrop for Everyone", isOn: Binding(
                    get: { noAirDropLimit },
                    set: { setAirDrop(enabled: $0) }
                ))
                .disabled(busy || !canWrite)
            }

            Section {
                Button {
                    refresh()
                } label: {
                    Label(L("Refresh State"), systemImage: "arrow.clockwise")
                }
                .disabled(busy || !canWrite)
                if !status.isEmpty {
                    Text(status).font(.caption).foregroundColor(.secondary)
                }
            }

            Section(footer: Text(L("These values are written through KernelX's VFS primitive. Initialize System first if the toggle is off."))) {
                EmptyView()
            }
        }
        .navigationTitle("Preference Switches")
        .onAppear { refresh() }
        .onChange(of: mgr.vfsready) { _ in refresh() }
        .onChange(of: mgr.sbxready) { _ in refresh() }
    }

    private func readBool(path: String, key: String) -> Bool {
        let res = mgr.getplistvalue(path: path, key: key)
        if res.ok {
            return (res.value as? NSNumber)?.boolValue ?? (res.value as? Bool) ?? false
        }
        return false
    }

    private func refresh() {
        guard canWrite else {
            status = L("Initialize System first to read or change these settings.")
            return
        }
        // SpringBoard's own file wins over the global one.
        let own = mgr.getplistvalue(path: springBoardPrefs, key: parallaxKey)
        let global = mgr.getplistvalue(path: globalPrefs, key: parallaxKey)
        let value = own.ok ? own.value : global.value
        noParallax = (value as? NSNumber)?.boolValue ?? (value as? Bool) ?? false
        noAirDropLimit = readBool(path: sharingPrefs, key: airDropKey)
        status = ""
    }

    private func writePath(_ path: String, key: String, value: Bool) -> Bool {
        let res = mgr.setplistvalue(path: path, key: (key, NSNumber(value: value)), force: true)
        if res.ok { lara_flush_cfprefsd() }
        mgr.logmsg("[SWITCH] \(key)=\(value ? 1 : 0) -> \(res.ok ? "ok" : "failed")")
        return res.ok
    }

    private func setSwitch(key: String, enabled: Bool) {
        busy = true
        status = L("Writing preference…")
        DispatchQueue.global(qos: .userInitiated).async {
            var ok = writePath(globalPrefs, key: key, value: enabled)
            if ok {
                // Clear any opposite value another tool wrote to SpringBoard's own file.
                let own = mgr.getplistvalue(path: springBoardPrefs, key: key)
                if own.ok, let num = own.value as? NSNumber, num.boolValue != enabled {
                    ok = writePath(springBoardPrefs, key: key, value: enabled)
                }
            }
            DispatchQueue.main.async {
                busy = false
                noParallax = enabled
                status = ok ? L("Preference written. Respring to apply.")
                            : L("Could not write the preference. Check the log.")
            }
        }
    }

    private func setAirDrop(enabled: Bool) {
        busy = true
        status = L("Writing preference…")
        DispatchQueue.global(qos: .userInitiated).async {
            let ok = writePath(sharingPrefs, key: airDropKey, value: enabled)
            DispatchQueue.main.async {
                busy = false
                noAirDropLimit = enabled
                status = ok ? L("Preference written. Takes effect right away.")
                            : L("Could not write the preference. Check the log.")
            }
        }
    }
}
