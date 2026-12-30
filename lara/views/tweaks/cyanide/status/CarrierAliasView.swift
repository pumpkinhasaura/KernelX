//
//  CarrierAliasView.swift
//  KernelX — Carrier Alias (Cyanide beta-7 port)
//
//  Shows another name for a carrier in the status bar, Lock Screen and
//  Control Center. Display only: rules are keyed by the carrier's own name.
//

import SwiftUI

struct CarrierAliasView: View {
    @ObservedObject var mgr: laramgr
    @AppStorage("cy.carrieralias.rules") private var rulesJSON: String = "[]"
    @State private var rules: [String: String] = [:]
    @State private var seen: [String] = []
    @State private var newCarrier: String = ""
    @State private var newShown: String = ""
    @State private var status: String = ""
    @State private var working = false
    @State private var loaded = false

    var body: some View {
        List {
            Section(header: HeaderLabel(text: L("Carrier Names"), icon: "antenna.radiowaves.left.and.right"),
                    footer: Text(L("Enter the carrier name iOS shows for your line, then the name to show instead. Rules follow the carrier's own name when eSIMs swap. Restart or respring if a label does not update."))) {
                ForEach(seen, id: \.self) { carrier in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(carrier).font(.headline)
                        TextField(L("Shown as (leave empty for real name)"), text: binding(for: carrier))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                }
                HStack {
                    TextField(L("Real carrier name"), text: $newCarrier)
                        .autocorrectionDisabled()
                    TextField(L("Shown name"), text: $newShown)
                        .autocorrectionDisabled()
                    Button {
                        addCustom()
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                    .disabled(newCarrier.trimmingCharacters(in: .whitespaces).isEmpty || newShown.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                let customKeys = rules.keys.filter { !seen.contains($0) }.sorted()
                if !customKeys.isEmpty {
                    ForEach(customKeys, id: \.self) { carrier in
                        HStack {
                            Text(carrier)
                            Spacer()
                            TextField(L("Shown name"), text: binding(for: carrier))
                                .multilineTextAlignment(.trailing)
                                .autocorrectionDisabled()
                        }
                    }
                }
            }

            Section(header: HeaderLabel(text: L("Actions"), icon: "wrench.and.screwdriver")) {
                Button {
                    apply()
                } label: {
                    if working {
                        HStack { Text(L("Applying…")); Spacer(); ProgressView() }
                    } else {
                        Label(L("Apply Carrier Aliases"), systemImage: "checkmark.circle.fill")
                    }
                }
                .disabled(working || !mgr.rcready)
                Button(role: .destructive) {
                    stop()
                } label: {
                    Label(L("Restore Real Carrier Names"), systemImage: "arrow.uturn.backward")
                }
                .disabled(working || !mgr.rcready)
                if !mgr.rcready {
                    Text(L("Initialize RemoteCall on SpringBoard first."))
                        .font(.caption)
                        .foregroundColor(.orange)
                }
                if !status.isEmpty {
                    Text(status).font(.caption).foregroundColor(.secondary)
                }
                Text(String(format: L("Saved state: %@"), cy_carrieralias_has_state() ? L("yes") : L("no")))
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            CyanideStatusLogBox()
        }
        .navigationTitle("Carrier Alias")
        .onAppear {
            cySyncVarRW(mgr)
            if !loaded {
                loaded = true
                loadRules()
                readSeen()
            }
        }
    }

    private func binding(for carrier: String) -> Binding<String> {
        Binding(
            get: { rules[carrier] ?? "" },
            set: { rules[carrier] = $0 }
        )
    }

    private func loadRules() {
        guard let data = rulesJSON.data(using: .utf8),
              let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: String]] else { return }
        for r in arr {
            if let c = r["carrier"], let s = r["shown"], !c.isEmpty, !s.isEmpty {
                rules[c] = s
            }
        }
    }

    private func saveRules() {
        let arr = rules.filter { !$0.key.isEmpty && !$0.value.trimmingCharacters(in: .whitespaces).isEmpty }
            .map { ["carrier": $0.key, "shown": $0.value] }
        if let data = try? JSONSerialization.data(withJSONObject: arr),
           let text = String(data: data, encoding: .utf8) {
            rulesJSON = text
        }
    }

    private func addCustom() {
        let c = newCarrier.trimmingCharacters(in: .whitespacesAndNewlines)
        let s = newShown.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !c.isEmpty, !s.isEmpty else { return }
        rules[c] = s
        newCarrier = ""
        newShown = ""
    }

    private func readSeen() {
        var buf = [CChar](repeating: 0, count: 4096)
        cy_carrieralias_seen(&buf, buf.count)
        let json = String(cString: buf)
        if let data = json.data(using: .utf8),
           let arr = try? JSONSerialization.jsonObject(with: data) as? [String] {
            seen = arr
            for c in arr where rules[c] == nil { rules[c] = "" }
        }
    }

    private func apply() {
        saveRules()
        working = true
        status = L("Applying carrier aliases…")
        DispatchQueue.global(qos: .userInitiated).async {
            let proc = cyProcPtr(mgr)
            let ok = rulesJSON.withCString { cy_carrieralias_apply(proc, $0) }
            DispatchQueue.main.async {
                working = false
                readSeen()
                status = ok
                    ? L("Carrier aliases applied. Check the status bar or wait a moment for the carrier label to refresh.")
                    : L("Carrier Alias could not apply. Check the log for the reason.")
                mgr.logmsg("[CarrierAlias] apply ok=\(ok)")
            }
        }
    }

    private func stop() {
        working = true
        status = L("Restoring real carrier names…")
        DispatchQueue.global(qos: .userInitiated).async {
            let ok = cy_carrieralias_stop(cyProcPtr(mgr))
            DispatchQueue.main.async {
                working = false
                status = ok ? L("Real carrier names restored.") : L("Could not restore carrier names; a respring brings them back.")
                mgr.logmsg("[CarrierAlias] stop ok=\(ok)")
            }
        }
    }
}
