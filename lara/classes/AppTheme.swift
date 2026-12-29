//
//  AppTheme.swift
//  KernelX
//
//  User customization for the KernelX shell: accent colour, page background,
//  section-header icon colour and the main-screen brand header. Stored in
//  UserDefaults and shared through AppTheme.shared.
//

import SwiftUI
import UIKit
import Combine

// MARK: - Accent presets

enum KXAccentPreset: String, CaseIterable, Identifiable {
    case green
    case mint
    case cyan
    case blue
    case indigo
    case violet
    case pink
    case orange
    case gold
    case red

    var id: String { rawValue }

    var title: String {
        switch self {
        case .green: return "Kernel Green"
        case .mint: return "Mint"
        case .cyan: return "Cyan"
        case .blue: return "Blue"
        case .indigo: return "Indigo"
        case .violet: return "Violet"
        case .pink: return "Pink"
        case .orange: return "Orange"
        case .gold: return "Gold"
        case .red: return "Red"
        }
    }

    var color: Color {
        switch self {
        case .green: return Color(red: 0.19, green: 0.82, blue: 0.35)
        case .mint: return Color(red: 0.00, green: 0.78, blue: 0.75)
        case .cyan: return Color(red: 0.20, green: 0.70, blue: 0.95)
        case .blue: return Color(red: 0.04, green: 0.52, blue: 1.00)
        case .indigo: return Color(red: 0.35, green: 0.34, blue: 0.84)
        case .violet: return Color(red: 0.58, green: 0.30, blue: 0.95)
        case .pink: return Color(red: 1.00, green: 0.18, blue: 0.55)
        case .orange: return Color(red: 1.00, green: 0.58, blue: 0.00)
        case .gold: return Color(red: 0.94, green: 0.77, blue: 0.20)
        case .red: return Color(red: 1.00, green: 0.27, blue: 0.23)
        }
    }
}

// MARK: - Background styles

enum KXBackgroundStyle: String, CaseIterable, Identifiable {
    case system
    case midnight
    case graphite
    case trueBlack
    case accentGlow

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "System"
        case .midnight: return "Midnight"
        case .graphite: return "Graphite"
        case .trueBlack: return "True Black"
        case .accentGlow: return "Accent Glow"
        }
    }

    var subtitle: String {
        switch self {
        case .system: return "Default iOS grouped background"
        case .midnight: return "Deep blue to violet gradient"
        case .graphite: return "Soft dark charcoal gradient"
        case .trueBlack: return "Pure black for OLED"
        case .accentGlow: return "Your accent colour glowing from the top"
        }
    }

    @ViewBuilder
    var preview: some View {
        switch self {
        case .system:
            Color(.systemGroupedBackground)
        case .midnight:
            LinearGradient(
                colors: [Color(red: 0.03, green: 0.04, blue: 0.11),
                         Color(red: 0.07, green: 0.05, blue: 0.16)],
                startPoint: .topLeading, endPoint: .bottomTrailing)
        case .graphite:
            LinearGradient(
                colors: [Color(red: 0.14, green: 0.14, blue: 0.15),
                         Color(red: 0.06, green: 0.06, blue: 0.07)],
                startPoint: .topLeading, endPoint: .bottomTrailing)
        case .trueBlack:
            Color.black
        case .accentGlow:
            LinearGradient(
                colors: [AppTheme.shared.accent.opacity(0.85),
                         Color(red: 0.05, green: 0.05, blue: 0.07)],
                startPoint: .top, endPoint: .bottom)
        }
    }
}

// MARK: - Section header icon style

enum KXHeaderIconStyle: String, CaseIterable, Identifiable {
    case plain
    case accent
    case colorful

    var id: String { rawValue }

    var title: String {
        switch self {
        case .plain: return "Plain"
        case .accent: return "Accent"
        case .colorful: return "Colorful"
        }
    }
}

// MARK: - Color helpers

extension Color {
    /// Build a colour from "#RRGGBB" or "#RRGGBBAA" (leading '#' optional).
    init(kxHex: String) {
        let hex = kxHex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&value)
        let r, g, b, a: Double
        switch hex.count {
        case 8:
            r = Double((value >> 24) & 0xFF) / 255
            g = Double((value >> 16) & 0xFF) / 255
            b = Double((value >> 8) & 0xFF) / 255
            a = Double(value & 0xFF) / 255
        default:
            r = Double((value >> 16) & 0xFF) / 255
            g = Double((value >> 8) & 0xFF) / 255
            b = Double(value & 0xFF) / 255
            a = 1
        }
        self = Color(.sRGB, red: r, green: g, blue: b, opacity: a)
    }

    /// "#RRGGBB" representation, or nil when the colour cannot be converted.
    var kxHexString: String? {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard ui.getRed(&r, green: &g, blue: &b, alpha: &a) else { return nil }
        func clamp(_ v: CGFloat) -> Int { max(0, min(255, Int(round(v * 255)))) }
        return String(format: "#%02X%02X%02X", clamp(r), clamp(g), clamp(b))
    }
}

// MARK: - Theme store

final class AppTheme: ObservableObject {
    static let shared = AppTheme()

    private enum Keys {
        static let accent = "kx.theme.accent"
        static let customEnabled = "kx.theme.customAccentEnabled"
        static let customHex = "kx.theme.customAccentHex"
        static let background = "kx.theme.background"
        static let headerIcons = "kx.theme.headerIcons"
        static let brandHeader = "kx.theme.brandHeader"
    }

    private let defaults = UserDefaults.standard

    @Published var accentPreset: KXAccentPreset {
        didSet { defaults.set(accentPreset.rawValue, forKey: Keys.accent) }
    }
    @Published var useCustomAccent: Bool {
        didSet { defaults.set(useCustomAccent, forKey: Keys.customEnabled) }
    }
    @Published var customAccentHex: String {
        didSet { defaults.set(customAccentHex, forKey: Keys.customHex) }
    }
    @Published var backgroundStyle: KXBackgroundStyle {
        didSet { defaults.set(backgroundStyle.rawValue, forKey: Keys.background) }
    }
    @Published var headerIconStyle: KXHeaderIconStyle {
        didSet { defaults.set(headerIconStyle.rawValue, forKey: Keys.headerIcons) }
    }
    @Published var showBrandHeader: Bool {
        didSet { defaults.set(showBrandHeader, forKey: Keys.brandHeader) }
    }

    private init() {
        accentPreset = KXAccentPreset(rawValue: defaults.string(forKey: Keys.accent) ?? "") ?? .green
        useCustomAccent = defaults.bool(forKey: Keys.customEnabled)
        customAccentHex = defaults.string(forKey: Keys.customHex) ?? "#30D158"
        backgroundStyle = KXBackgroundStyle(rawValue: defaults.string(forKey: Keys.background) ?? "") ?? .system
        headerIconStyle = KXHeaderIconStyle(rawValue: defaults.string(forKey: Keys.headerIcons) ?? "") ?? .accent
        showBrandHeader = defaults.object(forKey: Keys.brandHeader) as? Bool ?? true
    }

    // MARK: Derived values

    var accent: Color {
        useCustomAccent ? Color(kxHex: customAccentHex) : accentPreset.color
    }

    /// Binding-friendly colour for the SwiftUI ColorPicker.
    var customAccent: Color {
        get { Color(kxHex: customAccentHex) }
        set {
            guard let hex = newValue.kxHexString, hex != customAccentHex else { return }
            customAccentHex = hex
        }
    }

    @ViewBuilder
    var backgroundView: some View {
        switch backgroundStyle {
        case .system:
            Color(.systemGroupedBackground).ignoresSafeArea()
        case .midnight:
            LinearGradient(
                colors: [Color(red: 0.03, green: 0.04, blue: 0.11),
                         Color(red: 0.07, green: 0.05, blue: 0.16)],
                startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        case .graphite:
            LinearGradient(
                colors: [Color(red: 0.14, green: 0.14, blue: 0.15),
                         Color(red: 0.06, green: 0.06, blue: 0.07)],
                startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        case .trueBlack:
            Color.black.ignoresSafeArea()
        case .accentGlow:
            ZStack {
                Color(.systemGroupedBackground)
                RadialGradient(
                    colors: [accent.opacity(0.38), accent.opacity(0.0)],
                    center: .top, startRadius: 8, endRadius: 560)
            }
            .ignoresSafeArea()
        }
    }

    private static let colorfulPalette: [Color] = [
        .red, .orange, .yellow, .green, .mint, .teal, .cyan, .blue, .indigo, .purple, .pink
    ]

    func headerIconColor(for text: String) -> Color {
        switch headerIconStyle {
        case .plain:
            return .primary
        case .accent:
            return accent
        case .colorful:
            var hash = 0
            for scalar in text.unicodeScalars {
                hash = (hash &* 31 &+ Int(scalar.value)) & 0x7fffffff
            }
            return Self.colorfulPalette[hash % Self.colorfulPalette.count]
        }
    }

    /// Soft fill used behind the brand header card.
    var brandCardColors: [Color] {
        [accent.opacity(0.30), accent.opacity(0.08)]
    }

    func reset() {
        accentPreset = .green
        useCustomAccent = false
        customAccentHex = "#30D158"
        backgroundStyle = .system
        headerIconStyle = .accent
        showBrandHeader = true
    }
}

// MARK: - Themed list

/// Hides the default grouped-list background and paints the theme's own
/// background behind the rows. Apply to the root `List` of a screen.
struct KXThemedList: ViewModifier {
    @ObservedObject private var theme = AppTheme.shared

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background { theme.backgroundView }
    }
}

extension View {
    func kxThemedList() -> some View {
        modifier(KXThemedList())
    }
}

// MARK: - Brand header

/// Brand card shown at the top of the main screen and in the appearance editor.
struct KXBrandHeader: View {
    @ObservedObject private var theme = AppTheme.shared

    var body: some View {
        HStack(spacing: 14) {
            AppIcon()
            VStack(alignment: .leading, spacing: 3) {
                Text(AppInfo.appName)
                    .font(.system(.title2, weight: .bold))
                Text(L("Kernel & system customization toolbox"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text(LF("Version %@ (%@)", AppInfo.appVersion, AppInfo.appBuild))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
    }
}
