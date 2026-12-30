//
//  CylinderTweaksView.swift
//  KernelX — Cylinder (upstream ios-cylinder v1.1.0)
//
//  The upstream effect is baked in KernelX as recorded Core Animation
//  keyframes and installed into SpringBoard's page layers through RemoteCall.
//  Effects come from CylinderScripts.json (MIT, Cylinder-Reborn authors).
//

import SwiftUI

struct CylinderTweaksView: View {
    @ObservedObject var mgr: laramgr
    @AppStorage("cy.cylinder.effect") private var effect: String = "Cube"
    @AppStorage("cy.cylinder.enabled") private var enabled: Bool = false
    @State private var effects: [String] = []
    @State private var loading = true
    @State private var running = false
    @State private var status = ""
    @State private var filter = ""

    private var filtered: [String] {
        let q = filter.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return effects }
        return effects.filter { $0.lowercased().contains(q) }
    }

    private var builtinEffects: [String] {
        effects.filter { !$0.contains("/") }
    }
    private var scriptEffects: [String] {
        effects.filter { $0.contains("/") }
    }

    var body: some View {
        List {
            Section(header: HeaderLabel(text: "Cylinder", icon: "circle.dashed"),
                    footer: Text("Applied once; SpringBoard then runs the effect by itself while you swipe between Home Screen pages, until you stop it or SpringBoard restarts. Pick one effect, or several to combine them.")) {
                Toggle(L("Enable Cylinder"), isOn: $enabled)
                HStack {
                    Text(L("Current Effect"))
                    Spacer()
                    Text(cylinder_effect_summary(effect) ?? effect)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.trailing)
                }
                CyanideHomeRunButton(title: "Apply Cylinder", systemImage: "play.circle.fill",
                                     disabled: !mgr.rcready || running, running: running) {
                    apply()
                }
                Button(role: .destructive) {
                    stop()
                } label: {
                    Label(L("Stop Cylinder"), systemImage: "stop.circle")
                }
                .disabled(!mgr.rcready || running)
                if !mgr.rcready {
                    Text(L("Initialize RemoteCall on SpringBoard first."))
                        .font(.caption)
                        .foregroundColor(.orange)
                }
                if !status.isEmpty {
                    Text(status)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .textSelection(.enabled)
                }
            }

            if loading {
                Section {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(L("Loading effects…")).foregroundColor(.secondary)
                    }
                }
            } else {
                if filtered.isEmpty {
                    Section {
                        Text(L("No effects match this search.")).foregroundColor(.secondary)
                    }
                }
                if !builtinEffects.isEmpty {
                    Section(header: HeaderLabel(text: "Built-in Effects", icon: "cube")) {
                        ForEach(filtered.filter { !$0.contains("/") }, id: \.self) { item in
                            row(item, title: item, author: "Cyanide")
                        }
                    }
                }
                if !scriptEffects.isEmpty {
                    Section(header: HeaderLabel(text: "Script Effects", icon: "sparkles")) {
                        ForEach(filtered.filter { $0.contains("/") }, id: \.self) { item in
                            row(item, title: item.split(separator: "/").last.map(String.init) ?? item,
                                author: item.split(separator: "/").first.map(String.init) ?? "")
                        }
                    }
                }
            }

            Section(header: HeaderLabel(text: "Credits & License", icon: "info.circle")) {
                Text("Cylinder by Reed Weichler and Ryan Nair, with effects by the Cylinder-Reborn contributors. Recorded-animation engine from vishalvinjapuri/ios-cylinder v1.1.0 (MIT). Embedded Lua 5.5.1 (MIT).")
                    .font(.footnote)
                Link("ios-cylinder on GitHub", destination: URL(string: "https://github.com/vishalvinjapuri/ios-cylinder")!)
                Link("Cylinder-Reborn on GitHub", destination: URL(string: "https://github.com/ryannair05/Cylinder-Reborn")!)
            }
        }
        .navigationTitle("Cylinder")
        .searchable(text: $filter, prompt: L("Search effects"))
        .onAppear {
            CyanideHomeRuntime.bootstrap()
            loadEffects()
        }
    }

    @ViewBuilder
    private func row(_ item: String, title: String, author: String) -> some View {
        Button {
            effect = item
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).foregroundColor(.primary)
                    if !author.isEmpty {
                        Text(author).font(.caption).foregroundColor(.secondary)
                    }
                }
                Spacer()
                if effect == item {
                    Image(systemName: "checkmark").foregroundColor(.accentColor)
                }
            }
        }
    }

    private func loadEffects() {
        guard effects.isEmpty else { loading = false; return }
        loading = true
        DispatchQueue.global(qos: .userInitiated).async {
            let list = cyl_all_effects() ?? []
            DispatchQueue.main.async {
                effects = list
                loading = false
                if !list.isEmpty && !list.contains(effect) {
                    if list.contains("Cube") { effect = "Cube" } else { effect = list[0] }
                }
            }
        }
    }

    private func apply() {
        enabled = true
        running = true
        status = L("Applying Cylinder…")
        let chosen = effect
        CyanideHomeRuntime.runSpringBoard(mgr, name: "Cylinder apply") {
            cylinder_apply_in_session(chosen)
        } completion: { ok in
            running = false
            status = ok
                ? String(format: L("Cylinder is on: %@. Swipe between pages."),
                         cylinder_effect_summary(chosen) ?? chosen)
                : L("Cylinder could not apply. Check the log for the reason.")
        }
    }

    private func stop() {
        running = true
        status = L("Stopping Cylinder…")
        CyanideHomeRuntime.runSpringBoard(mgr, name: "Cylinder stop") {
            cylinder_stop_in_session()
        } completion: { ok in
            running = false
            if ok { enabled = false }
            status = ok ? L("Cylinder stopped. Pages scroll normally again.") : L("Cylinder could not stop cleanly; a respring clears it.")
        }
    }
}

#Preview {
    CylinderTweaksView(mgr: laramgr.shared)
}
