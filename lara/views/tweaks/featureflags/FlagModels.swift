//
//  FlagModels.swift
//  KernelX
//
//  Feature flag catalog and models. Adapted from FlagFlipper
//  (RomashkaTea/ios-flagflipper, AGPL-3.0).
//

import CoreFoundation
import Foundation

struct FlagID: Hashable {
    let domain: String
    let name: String
}

enum FlagOverrideState: Equatable {
    case unread
    case inherited
    case on
    case off

    var label: String {
        switch self {
        case .unread: return "Override not read"
        case .inherited: return "Use default"
        case .on: return "Forced on"
        case .off: return "Forced off"
        }
    }
}

struct FlagRecord: Identifiable {
    let key: FlagID
    let defaultEnabled: Bool?
    let developmentPhase: String?
    let override: FlagOverrideState
    let isDefinedBySystem: Bool

    var id: String { "\(key.domain)/\(key.name)" }

    var defaultLabel: String {
        if let defaultEnabled { return defaultEnabled ? "On" : "Off" }
        return "Unspecified"
    }
}

struct FlagPresetEntry: Hashable {
    let domain: String
    let name: String
    let enabled: Bool

    var id: FlagID { FlagID(domain: domain, name: name) }
}

enum FlagPresetCategory: String, CaseIterable {
    case solarium = "Solarium Tests (iOS 18 UI)"
    case ui = "UI Experiments"
    case legacy = "Legacy UI"
}

enum FlagPresetRisk: String {
    case verified = "Verified"
    case test = "Test"
    case experimental = "Experimental"
    case caution = "Caution"
}

struct FlagPreset: Identifiable {
    let id: String
    let title: String
    let summary: String
    let category: FlagPresetCategory
    let risk: FlagPresetRisk
    let entries: [FlagPresetEntry]

    static let catalog: [FlagPreset] = [
        FlagPreset(
            id: "swiftui-solarium-only",
            title: "SwiftUI Solarium Only",
            summary:
                "Force-off only SwiftUI/Solarium, the iOS 26 master Liquid Glass switch, to see how much of the old look comes from SwiftUI alone.",
            category: .solarium,
            risk: .test,
            entries: [
                FlagPresetEntry(domain: "SwiftUI", name: "Solarium", enabled: false)
            ]),
        FlagPreset(
            id: "solarium-companions",
            title: "Solarium Companion Trio",
            summary:
                "Force-off AppleMediaServices/Solarium, CoreCDP/SolariumV2, and Mail/SolariumSearch. This trio visibly changed notification chrome.",
            category: .solarium,
            risk: .test,
            entries: [
                FlagPresetEntry(domain: "AppleMediaServices", name: "Solarium", enabled: false),
                FlagPresetEntry(domain: "CoreCDP", name: "SolariumV2", enabled: false),
                FlagPresetEntry(domain: "Mail", name: "SolariumSearch", enabled: false),
            ]),
        FlagPreset(
            id: "solarium-core",
            title: "iOS 18 UI — Solarium Off (Verified Combo)",
            summary:
                "The four Solarium overrides already proven to boot into the iOS 18-style UI on iOS 27. Forces SwiftUI, AppleMediaServices, CoreCDP, and Mail Solarium flags off. Apply and reboot.",
            category: .solarium,
            risk: .verified,
            entries: [
                FlagPresetEntry(domain: "SwiftUI", name: "Solarium", enabled: false),
                FlagPresetEntry(domain: "AppleMediaServices", name: "Solarium", enabled: false),
                FlagPresetEntry(domain: "CoreCDP", name: "SolariumV2", enabled: false),
                FlagPresetEntry(domain: "Mail", name: "SolariumSearch", enabled: false),
            ]),
        FlagPreset(
            id: "solarium-full",
            title: "Liquid Glass — Full Off",
            summary:
                "All known Solarium/Liquid Glass switches from the community iOS 18 UI set. Includes the verified combo plus SpringBoard, IconServices, DocumentCamera, Photos, and Sharing.",
            category: .solarium,
            risk: .caution,
            entries: [
                FlagPresetEntry(domain: "SwiftUI", name: "Solarium", enabled: false),
                FlagPresetEntry(domain: "AppleMediaServices", name: "Solarium", enabled: false),
                FlagPresetEntry(domain: "CoreCDP", name: "SolariumV2", enabled: false),
                FlagPresetEntry(domain: "Mail", name: "SolariumSearch", enabled: false),
                FlagPresetEntry(domain: "SpringBoard", name: "SolariumElasticHUD", enabled: false),
                FlagPresetEntry(domain: "IconServices", name: "EnhancedGlass", enabled: false),
                FlagPresetEntry(domain: "IconServices", name: "SolariumCornerRadius", enabled: false),
                FlagPresetEntry(domain: "DocumentCamera", name: "CaptureLiquidGlass", enabled: false),
                FlagPresetEntry(domain: "Photos", name: "SolariumGridMagicPocket", enabled: false),
                FlagPresetEntry(domain: "Sharing", name: "ShareSheetSolarium", enabled: false),
            ]),
        FlagPreset(
            id: "ios27-fun-extras",
            title: "iOS 27 Fun Extras",
            summary:
                "Force-on Posters/Duvet, SpringBoard/SwiftUITimeAnimation, and Music/phoenix: wallpaper Done returns to the Lock Screen, animated clock, and Stories-style track previews.",
            category: .ui,
            risk: .experimental,
            entries: [
                FlagPresetEntry(domain: "Posters", name: "Duvet", enabled: true),
                FlagPresetEntry(domain: "SpringBoard", name: "SwiftUITimeAnimation", enabled: true),
                FlagPresetEntry(domain: "Music", name: "phoenix", enabled: true),
            ]),
        FlagPreset(
            id: "classic-photos",
            title: "Classic Photos UI",
            summary:
                "Force-off Photos/Lemonade to test the older Photos interface. It may do nothing or glitch Photos on iOS 27.",
            category: .ui,
            risk: .experimental,
            entries: [
                FlagPresetEntry(domain: "Photos", name: "Lemonade", enabled: false)
            ]),
        FlagPreset(
            id: "corner-pocket",
            title: "Notification Morph (CornerPocket)",
            summary:
                "Force-on SpringBoard/CornerPocket to test the Notification Center morph out of the status-bar clock. It may need the new Siri Spotlight UI and can destabilize SpringBoard.",
            category: .ui,
            risk: .caution,
            entries: [
                FlagPresetEntry(domain: "SpringBoard", name: "CornerPocket", enabled: true)
            ]),
        FlagPreset(
            id: "legacy-extras",
            title: "iOS 18 Legacy Extras",
            summary:
                "Force-enables the legacy UI switches bundled with the community iOS 18 Global.plist (AppKit, Messages, Siri UI, SpringBoard, and more).",
            category: .legacy,
            risk: .experimental,
            entries: [
                FlagPresetEntry(domain: "AppKit", name: "Glade", enabled: true),
                FlagPresetEntry(domain: "InCallService", name: "CleethorpesEnabled", enabled: true),
                FlagPresetEntry(domain: "Kettle", name: "SensitiveUI", enabled: true),
                FlagPresetEntry(domain: "Messages", name: "gp", enabled: true),
                FlagPresetEntry(domain: "Messages", name: "i", enabled: true),
                FlagPresetEntry(domain: "Messages", name: "m", enabled: true),
                FlagPresetEntry(domain: "Messages", name: "p", enabled: true),
                FlagPresetEntry(domain: "SiriUI", name: "Pym", enabled: true),
                FlagPresetEntry(domain: "SpringBoard", name: "Avocado", enabled: true),
                FlagPresetEntry(domain: "SpringBoard", name: "Dewey", enabled: true),
                FlagPresetEntry(domain: "SpringBoard", name: "FluidAutoPiPForHomeButton", enabled: true),
                FlagPresetEntry(domain: "SpringBoard", name: "Huey", enabled: true),
                FlagPresetEntry(domain: "SpringBoard", name: "LoL", enabled: true),
                FlagPresetEntry(domain: "SpringBoard", name: "PictureInPicture", enabled: true),
            ]),
    ]
}

struct FlagError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

enum FlagCatalog {
    typealias Definitions = [String: [String: [String: Any]]]
    static let systemDirectory = "/System/Library/FeatureFlags/Domain"

    static func validComponent(_ name: String) -> Bool {
        !name.isEmpty && name != "." && name != ".." && name.utf8.count <= 200
            && name.utf8.allSatisfy { byte in
                (byte >= 65 && byte <= 90) || (byte >= 97 && byte <= 122)
                    || (byte >= 48 && byte <= 57) || byte == 45 || byte == 46 || byte == 95
            }
    }

    static func validFlagName(_ name: String) -> Bool {
        !name.isEmpty && name.utf8.count <= 512
            && !name.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) })
    }

    static func bool(_ value: Any?) -> Bool? {
        guard let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else { return nil }
        return number.boolValue
    }

    static func parseDomain(_ data: Data) throws -> [String: [String: Any]] {
        guard data.count <= 1_048_576,
              let root = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else { throw FlagError("Invalid feature flag domain plist") }
        var result: [String: [String: Any]] = [:]
        for (name, value) in root {
            guard validFlagName(name), let fields = value as? [String: Any] else {
                throw FlagError("Invalid flag entry \(name)")
            }
            result[name] = fields
        }
        return result
    }

    static func load() -> (definitions: Definitions, liveCount: Int) {
        var definitions: Definitions = [:]
        var liveCount = 0
        if let names = try? FileManager.default.contentsOfDirectory(atPath: systemDirectory) {
            for file in names where file.hasSuffix(".plist") {
                let domain = String(file.dropLast(6))
                guard validComponent(domain) else { continue }
                let path = "\(systemDirectory)/\(file)"
                guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
                      let entries = try? parseDomain(data)
                else { continue }
                definitions[domain] = entries
                liveCount += 1
            }
        }
        return (definitions, liveCount)
    }

    // Fallback reader that uses the KernelX VFS layer when the sandbox cannot list the system directory.
    static func load(viaVFS mgr: laramgr) -> (definitions: Definitions, liveCount: Int) {
        var definitions: Definitions = [:]
        var liveCount = 0
        guard mgr.vfsready, let entries = mgr.vfslistdir(path: systemDirectory) else { return (definitions, 0) }
        for entry in entries where !entry.isDir && entry.name.hasSuffix(".plist") {
            let domain = String(entry.name.dropLast(6))
            guard validComponent(domain) else { continue }
            guard let data = mgr.vfsread(path: "\(systemDirectory)/\(entry.name)"),
                  let parsed = try? parseDomain(data)
            else { continue }
            definitions[domain] = parsed
            liveCount += 1
        }
        return (definitions, liveCount)
    }
}
