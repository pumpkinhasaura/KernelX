//
//  FeatureFlagsView.swift
//  KernelX
//
//  Browse and force iOS system feature flags. Adapted from FlagFlipper
//  (RomashkaTea/ios-flagflipper, AGPL-3.0).
//

import SwiftUI

struct FeatureFlagsView: View {
    @EnvironmentObject private var mgr: laramgr
    @StateObject private var store = FlagStore(mgr: laramgr.shared)
    @ObservedObject private var theme = AppTheme.shared
    @State private var search = ""
    @State private var changedOnly = false
    @State private var showingAddFlag = false

    private var accessReady: Bool { mgr.dsready && mgr.vfsready }

    private var visible: [FlagRecord] {
        store.records.filter { record in
            (!changedOnly || record.override == .on || record.override == .off)
                && (search.isEmpty || record.key.domain.localizedCaseInsensitiveContains(search)
                    || record.key.name.localizedCaseInsensitiveContains(search))
        }
    }

    var body: some View {
        List {
            Section {
                NavigationLink {
                    FlagPresetsView(store: store)
                } label: {
                    Label("Presets (iOS 18 UI, Solarium, …)", systemImage: "sparkles")
                }
                Text(store.message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if store.needsOwnershipRepair {
                    Button("Repair Directory Ownership") { store.repairOwnership() }
                        .disabled(!accessReady || store.isBusy)
                }
                Toggle("Show forced values only", isOn: $changedOnly)
            } header: {
                HeaderLabel(text: "Feature Flags", icon: "flag")
            } footer: {
                Text("System definitions: \(store.liveDomainCount) live domains. An unspecified default is not an effective-state reading. A bad flag can crash an app or stop the device from booting.")
            }

            Section("Flags (\(visible.count))") {
                ForEach(visible) { record in
                    flagRow(record)
                }
            }
        }
        .kxThemedList()
        .tint(theme.accent)
        .navigationTitle("Feature Flags")
        .searchable(text: $search, prompt: "Flag or domain")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Add Flag", systemImage: "plus") { showingAddFlag = true }
                    .disabled(!accessReady || store.isBusy || store.needsOwnershipRepair)
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Refresh", systemImage: "arrow.clockwise") { store.refresh() }
            }
        }
        .sheet(isPresented: $showingAddFlag) {
            AddCustomFlagView(store: store)
        }
        .onAppear { store.refresh() }
        .onChange(of: mgr.vfsready) { _, _ in store.refresh() }
        .onChange(of: mgr.dsready) { _, _ in store.refresh() }
    }

    @ViewBuilder
    private func flagRow(_ record: FlagRecord) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(record.key.name).font(.body).textSelection(.enabled)
                Text(record.key.domain)
                    .font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                Text("\(record.override.label) · Definition: \(record.defaultLabel)")
                    .font(.caption2).foregroundStyle(.secondary)
                if let phase = record.developmentPhase {
                    Text("Phase: \(phase)").font(.caption2).foregroundStyle(.tertiary)
                }
            }
            Spacer(minLength: 0)
            Menu {
                Button("Force On", systemImage: "checkmark.circle") {
                    store.set(record.key, enabled: true)
                }
                Button("Force Off", systemImage: "xmark.circle") {
                    store.set(record.key, enabled: false)
                }
                Button("Use Default", systemImage: "arrow.uturn.backward") {
                    store.set(record.key, enabled: nil)
                }
            } label: {
                Image(systemName: record.override == .on ? "checkmark.circle.fill"
                    : record.override == .off ? "xmark.circle.fill" : "ellipsis.circle")
                    .font(.title3)
            }
            .disabled(!accessReady || store.isBusy || store.needsOwnershipRepair)
        }
        .padding(.vertical, 3)
    }
}

private enum FlagPresetAction {
    case apply
    case revert
}

private struct PendingFlagPreset: Identifiable {
    let preset: FlagPreset
    let action: FlagPresetAction
    var id: String { "\(preset.id)-\(action == .apply ? "apply" : "revert")" }
}

struct FlagPresetsView: View {
    @EnvironmentObject private var mgr: laramgr
    @ObservedObject var store: FlagStore
    @ObservedObject private var theme = AppTheme.shared
    @State private var pendingPreset: PendingFlagPreset?
    @State private var search = ""
    @State private var expandedPresets: Set<String> = []
    @State private var collapsedPresets: Set<String> = []

    private var accessReady: Bool { mgr.dsready && mgr.vfsready }

    private var overrides: [FlagID: FlagOverrideState] {
        var result: [FlagID: FlagOverrideState] = [:]
        for record in store.records { result[record.key] = record.override }
        return result
    }

    private var trimmedSearch: String {
        search.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var matchingPresets: [FlagPreset] {
        let query = trimmedSearch
        return FlagPreset.catalog.filter { matches($0, query: query) }
    }

    private func matchesMetadata(_ preset: FlagPreset, query: String) -> Bool {
        preset.title.localizedCaseInsensitiveContains(query)
            || preset.summary.localizedCaseInsensitiveContains(query)
            || preset.category.rawValue.localizedCaseInsensitiveContains(query)
            || preset.risk.rawValue.localizedCaseInsensitiveContains(query)
    }

    private func matchesEntry(_ entry: FlagPresetEntry, query: String) -> Bool {
        entry.domain.localizedCaseInsensitiveContains(query)
            || entry.name.localizedCaseInsensitiveContains(query)
            || "\(entry.domain)/\(entry.name)".localizedCaseInsensitiveContains(query)
    }

    private func matches(_ preset: FlagPreset, query: String) -> Bool {
        query.isEmpty || matchesMetadata(preset, query: query)
            || preset.entries.contains { matchesEntry($0, query: query) }
    }

    // When a search only matches flags inside a preset, open its flag list so
    // the matching entries are visible without an extra tap.
    private func showsMatchingFlags(_ preset: FlagPreset) -> Bool {
        let query = trimmedSearch
        guard !query.isEmpty, !matchesMetadata(preset, query: query) else { return false }
        return preset.entries.contains { matchesEntry($0, query: query) }
    }

    private func expansion(_ preset: FlagPreset) -> Binding<Bool> {
        Binding(
            get: {
                if expandedPresets.contains(preset.id) { return true }
                if collapsedPresets.contains(preset.id) { return false }
                return showsMatchingFlags(preset)
            },
            set: { isExpanded in
                if isExpanded {
                    expandedPresets.insert(preset.id)
                    collapsedPresets.remove(preset.id)
                } else {
                    expandedPresets.remove(preset.id)
                    collapsedPresets.insert(preset.id)
                }
            })
    }

    var body: some View {
        List {
            Section {
                Text(store.message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if store.needsOwnershipRepair {
                    Button("Repair Directory Ownership") { store.repairOwnership() }
                        .disabled(!accessReady || store.isBusy)
                }
            } header: {
                HeaderLabel(text: "Presets", icon: "sparkles")
            } footer: {
                Text("Apply one preset at a time and reboot. Revert removes only that preset's overrides. A bad flag can crash an app or stop the device from booting; keep a backup and Find My on.")
            }

            ForEach(FlagPresetCategory.allCases, id: \.self) { category in
                let presets = matchingPresets.filter { $0.category == category }
                if !presets.isEmpty {
                    Section(category.rawValue) {
                        ForEach(presets) { preset in
                            presetRow(preset)
                        }
                    }
                }
            }

            if !trimmedSearch.isEmpty && matchingPresets.isEmpty {
                Section {
                    Text("No presets or flags match \"\(trimmedSearch)\".")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .kxThemedList()
        .tint(theme.accent)
        .navigationTitle("Flag Presets")
        .searchable(text: $search, prompt: "Preset, flag, domain, or category")
        .onChange(of: search) { _, _ in
            expandedPresets.removeAll()
            collapsedPresets.removeAll()
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Refresh", systemImage: "arrow.clockwise") { store.refresh() }
            }
        }
        .confirmationDialog(
            pendingPreset?.action == .apply
                ? "Apply \(pendingPreset?.preset.title ?? "preset")?"
                : "Revert \(pendingPreset?.preset.title ?? "preset")?",
            isPresented: Binding(
                get: { pendingPreset != nil },
                set: { if !$0 { pendingPreset = nil } }),
            titleVisibility: .visible,
            presenting: pendingPreset
        ) { pending in
            if pending.action == .apply {
                Button("Apply Preset", role: .destructive) {
                    store.applyPreset(pending.preset)
                    pendingPreset = nil
                }
            } else {
                Button("Revert Preset", role: .destructive) {
                    store.revertPreset(pending.preset)
                    pendingPreset = nil
                }
            }
            Button("Cancel", role: .cancel) { pendingPreset = nil }
        } message: { pending in
            if pending.action == .apply {
                Text("This writes \(pending.preset.entries.count) flags at once. Expect some broken UI. You can undo it with Revert.")
            } else {
                Text("This removes only this preset's overrides and restores those flags to their system defaults. Other overrides stay.")
            }
        }
        .onAppear { store.refresh() }
        .onChange(of: mgr.vfsready) { _, _ in store.refresh() }
        .onChange(of: mgr.dsready) { _, _ in store.refresh() }
    }

    @ViewBuilder
    private func presetRow(_ preset: FlagPreset) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(preset.title).font(.headline)
                Spacer(minLength: 4)
                Text(preset.risk.rawValue)
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(riskColor(preset.risk).opacity(0.16), in: Capsule())
                    .foregroundStyle(riskColor(preset.risk))
            }
            Text(preset.summary).font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 10) {
                Button("Apply") {
                    pendingPreset = PendingFlagPreset(preset: preset, action: .apply)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                Button("Revert") {
                    pendingPreset = PendingFlagPreset(preset: preset, action: .revert)
                }
                .controlSize(.small)
                if store.isBusy { ProgressView().controlSize(.small) }
                Spacer(minLength: 4)
                Text(presetStatus(preset)).font(.caption2).foregroundStyle(.secondary)
            }
            .disabled(!accessReady || store.isBusy || store.needsOwnershipRepair)
            DisclosureGroup("Flags (\(preset.entries.count))", isExpanded: expansion(preset)) {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(preset.entries, id: \.self) { entry in
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: entryMatches(entry) ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(entryMatches(entry) ? .green : .secondary)
                                .font(.caption)
                                .padding(.top, 2)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(entry.domain)/\(entry.name)")
                                    .font(.caption.monospaced())
                                    .textSelection(.enabled)
                                Text("Target: \(entry.enabled ? "Force On" : "Force Off") · Current: \(entryState(entry))")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .padding(.top, 4)
            }
            .font(.caption)
        }
        .padding(.vertical, 4)
    }

    private func presetStatus(_ preset: FlagPreset) -> String {
        guard accessReady else { return "Run Initialize System first" }
        let states = overrides
        let matched = preset.entries.filter { entry in
            states[entry.id] == (entry.enabled ? .on : .off)
        }.count
        return matched == preset.entries.count ? "Applied" : "\(matched)/\(preset.entries.count) set"
    }

    private func entryState(_ entry: FlagPresetEntry) -> String {
        guard accessReady else { return "Unread" }
        return (overrides[entry.id] ?? .unread).label
    }

    private func entryMatches(_ entry: FlagPresetEntry) -> Bool {
        overrides[entry.id] == (entry.enabled ? .on : .off)
    }

    private func riskColor(_ risk: FlagPresetRisk) -> Color {
        switch risk {
        case .verified: return .green
        case .test: return .blue
        case .experimental: return .orange
        case .caution: return .red
        }
    }
}

private struct AddCustomFlagView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: FlagStore
    @State private var domain = ""
    @State private var name = ""
    @State private var enabled = true
    @State private var errorText: String?

    private var trimmedDomain: String {
        domain.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canAdd: Bool {
        store.isAccessReady && !store.isBusy && !store.needsOwnershipRepair
            && !trimmedDomain.isEmpty && !trimmedName.isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Custom Flag") {
                    TextField("Domain (for example: Global)", text: $domain)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Flag name", text: $name)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Picker("Initial override", selection: $enabled) {
                        Text("Force On").tag(true)
                        Text("Force Off").tag(false)
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    Text("Writes an override entry to FeatureFlags/Domain/\(trimmedDomain.isEmpty ? "<domain>" : trimmedDomain).plist. The flag does not need an existing system definition.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let errorText {
                        Text(errorText)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Add Custom Flag")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        guard store.addCustomFlag(
                            domain: trimmedDomain, name: trimmedName, enabled: enabled
                        ) else {
                            errorText = store.message
                            return
                        }
                        dismiss()
                    }
                    .disabled(!canAdd)
                }
            }
        }
    }
}
