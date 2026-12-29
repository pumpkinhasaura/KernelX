//
//  FlagStore.swift
//  KernelX
//
//  State and actions for the Feature Flags screen. Adapted from FlagFlipper
//  (RomashkaTea/ios-flagflipper, AGPL-3.0).
//
//  All kernel reads and writes run on a background queue so the screen stays
//  responsive and every action shows visible feedback.
//

import Combine
import Foundation

private struct FlagSnapshot {
    let records: [FlagRecord]
    let overrideFiles: [String: Data]
    let liveDomainCount: Int
    let needsRepair: Bool
    let message: String
}

final class FlagStore: ObservableObject {
    @Published private(set) var records: [FlagRecord] = []
    @Published private(set) var message = "Loading the feature flag catalog…"
    @Published private(set) var liveDomainCount = 0
    @Published private(set) var isBusy = false
    @Published private(set) var needsOwnershipRepair = false

    private struct Snapshot { let data: Data? }
    private var snapshots: [String: Snapshot] = [:]
    private let mgr: laramgr

    init(mgr: laramgr) {
        self.mgr = mgr
    }

    // Feature Flags uses lara's kernel read and write layer (VFS + kernel ownership),
    // so only the kernel exploit and VFS need to be ready.
    var isAccessReady: Bool { mgr.dsready && mgr.vfsready }

    private static func loadSnapshot(mgr: laramgr) -> FlagSnapshot {
        do {
            let accessReady = mgr.dsready && mgr.vfsready
            // Read the live system definitions through the kernel VFS first.
            var loaded = FlagCatalog.load(viaVFS: mgr)
            if loaded.liveCount == 0 {
                loaded = FlagCatalog.load()
            }
            let definitions = loaded.definitions
            let liveDomainCount = loaded.liveCount

            let canReadOverrides = accessReady
            let overrideFiles = canReadOverrides ? try FlagStorage.readOverrides(mgr: mgr) : [:]
            var parsedOverrides: [String: [String: [String: Any]]] = [:]
            for (domain, data) in overrideFiles {
                parsedOverrides[domain] = try FlagCatalog.parseDomain(data)
            }

            let allDomains = Set(definitions.keys).union(parsedOverrides.keys)
            var result: [FlagRecord] = []
            for domain in allDomains.sorted() {
                let source = definitions[domain] ?? [:]
                let overrides = parsedOverrides[domain] ?? [:]
                for name in Set(source.keys).union(overrides.keys).sorted() {
                    let sourceFields = source[name] ?? [:]
                    let overrideFields = overrides[name] ?? [:]
                    let state: FlagOverrideState
                    if !canReadOverrides {
                        state = .unread
                    } else if let value = FlagCatalog.bool(overrideFields["Enabled"]) {
                        state = value ? .on : .off
                    } else {
                        state = .inherited
                    }
                    result.append(FlagRecord(
                        key: FlagID(domain: domain, name: name),
                        defaultEnabled: FlagCatalog.bool(sourceFields["Enabled"]),
                        developmentPhase: sourceFields["DevelopmentPhase"] as? String,
                        override: state,
                        isDefinedBySystem: source[name] != nil))
                }
            }

            let needsRepair = FlagStorage.hasOwnershipReceipts
            let message: String
            if !mgr.dsready || !mgr.vfsready {
                message = "Kernel read and write is not ready. On the KernelX tab, tap Initialize System first."
            } else if needsRepair {
                message = "A directory ownership receipt needs repair before any flag can change."
            } else if !canReadOverrides {
                message = "Catalog loaded. Kernel access to the override directory is not ready."
            } else {
                message = "\(result.count) flags across \(allDomains.count) domains. Restart affected apps or the device after changing a flag."
            }
            return FlagSnapshot(records: result, overrideFiles: overrideFiles,
                                liveDomainCount: liveDomainCount, needsRepair: needsRepair,
                                message: message)
        } catch {
            return FlagSnapshot(records: [], overrideFiles: [:], liveDomainCount: 0,
                                needsRepair: FlagStorage.hasOwnershipReceipts,
                                message: "Refresh failed: \(error.localizedDescription)")
        }
    }

    /// Reload the catalog and override files on a background queue.
    /// `notice` replaces the normal summary text, so an action result stays visible.
    func refresh(notice: String? = nil) {
        guard !isBusy else { return }
        isBusy = true
        message = "Refreshing feature flags…"
        let mgr = self.mgr
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let snapshot = Self.loadSnapshot(mgr: mgr)
            DispatchQueue.main.async {
                guard let self else { return }
                self.records = snapshot.records
                self.snapshots = snapshot.overrideFiles.mapValues { Snapshot(data: $0) }
                self.liveDomainCount = snapshot.liveDomainCount
                self.needsOwnershipRepair = snapshot.needsRepair
                self.isBusy = false
                self.message = notice ?? snapshot.message
            }
        }
    }

    func set(_ id: FlagID, enabled: Bool?) {
        guard !isBusy else { return }
        guard isAccessReady else {
            message = "Run Initialize System on the KernelX tab first"
            return
        }
        guard records.contains(where: { $0.key == id }) else {
            message = "Flag is not in the current catalog"
            return
        }
        let expected = snapshots[id.domain]?.data
        let domain = id.domain
        let name = id.name
        let mgr = self.mgr
        isBusy = true
        message = "Writing \(domain)/\(name)…"
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = Result { try FlagStorage.update(id, expected: expected, enabled: enabled, mgr: mgr) }
            DispatchQueue.main.async {
                guard let self else { return }
                self.isBusy = false
                switch result {
                case .success:
                    self.refresh(notice: "\(domain)/\(name): \(enabled.map { $0 ? "forced on" : "forced off" } ?? "using default").")
                case .failure(let error):
                    self.refresh(notice: "Change failed: \(error.localizedDescription)")
                }
            }
        }
    }

    @discardableResult
    func addCustomFlag(domain: String, name: String, enabled: Bool) -> Bool {
        guard !isBusy else { return false }
        guard isAccessReady else {
            message = "Run Initialize System on the KernelX tab first"
            return false
        }
        guard !FlagStorage.hasOwnershipReceipts else {
            message = "Repair directory ownership before adding a custom flag."
            return false
        }
        guard FlagCatalog.validComponent(domain) else {
            message = "Invalid domain. Use letters, digits, '.', '-', or '_' (max 200 characters)."
            return false
        }
        guard FlagCatalog.validFlagName(name) else {
            message = "Invalid flag name (max 512 characters, no control characters)."
            return false
        }
        let id = FlagID(domain: domain, name: name)
        guard !records.contains(where: { $0.key == id }) else {
            message = "\(domain)/\(name) is already in the list."
            return false
        }
        let expected = snapshots[domain]?.data
        let mgr = self.mgr
        isBusy = true
        message = "Writing \(domain)/\(name)…"
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = Result {
                try FlagStorage.update(id, expected: expected, enabled: enabled, mgr: mgr)
            }
            DispatchQueue.main.async {
                guard let self else { return }
                self.isBusy = false
                switch result {
                case .success:
                    self.refresh(notice: "Custom flag \(domain)/\(name): \(enabled ? "forced on" : "forced off").")
                case .failure(let error):
                    self.refresh(notice: "Add failed: \(error.localizedDescription)")
                }
            }
        }
        return true
    }

    func applyPreset(_ preset: FlagPreset) {
        writePreset(
            preset,
            changes: preset.entries.map {
                FlagStorageChange(id: $0.id, enabled: $0.enabled)
            })
    }

    func revertPreset(_ preset: FlagPreset) {
        writePreset(
            preset,
            changes: preset.entries.map {
                FlagStorageChange(id: $0.id, enabled: nil)
            })
    }

    private func writePreset(_ preset: FlagPreset, changes: [FlagStorageChange]) {
        guard !isBusy else { return }
        guard isAccessReady else {
            message = "Run Initialize System on the KernelX tab first"
            return
        }
        guard !FlagStorage.hasOwnershipReceipts else {
            message = "Repair directory ownership before applying a preset."
            return
        }
        let mgr = self.mgr
        isBusy = true
        message = "Writing \(preset.title)…"
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = Result { try FlagStorage.updateMany(changes, mgr: mgr) }
            DispatchQueue.main.async {
                guard let self else { return }
                self.isBusy = false
                switch result {
                case .success(let summary):
                    if summary.changedFlags == 0 {
                        self.refresh(notice: "\(preset.title): all flags already matched.")
                    } else {
                        self.refresh(notice:
                            "\(preset.title): \(summary.changedFlags) flag(s) in \(summary.changedDomains) domain(s) updated. Restart affected apps or reboot.")
                    }
                case .failure(let error):
                    self.refresh(notice: "Preset failed: \(error.localizedDescription)")
                }
            }
        }
    }

    func repairOwnership() {
        guard !isBusy else { return }
        guard isAccessReady else {
            message = "Run Initialize System on the KernelX tab first"
            return
        }
        let mgr = self.mgr
        isBusy = true
        message = "Repairing directory ownership…"
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = Result { try FlagStorage.repairOwnership(mgr: mgr) }
            DispatchQueue.main.async {
                guard let self else { return }
                self.isBusy = false
                switch result {
                case .success:
                    self.refresh(notice: "Directory ownership restored.")
                case .failure(let error):
                    self.refresh(notice: "Ownership repair failed: \(error.localizedDescription)")
                }
            }
        }
    }
}
