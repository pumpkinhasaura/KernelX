import SwiftUI

// MARK: - Shared UI pieces
//
// One visual language across every screen — "quiet pro tool":
// native inset-grouped lists with real separators, plain SF Symbol
// row icons in a single accent color at a single size and weight,
// native section headers, and no decorative gradients, floating
// cards, or colored icon chips anywhere.

/// A plain SF Symbol row icon. Every row icon in the app renders
/// through this view, so they all share one size, one weight, and
/// one color. Tweaks keep their own unique symbol (see
/// TweakCatalog.presentation) — only the rendering is uniform.
// MARK: - Large Text layout
//
// One trigger for the whole app: Dynamic Type .xxLarge and
// above, including .xxxLarge and every Accessibility size
// (.accessibility1–.accessibility5). The threshold was
// .xxxLarge (commit 5cd716bd) but the user's on-device
// screenshot proved the two-column Tweaks layout already
// breaks at .xxLarge: the 150pt Sections column wraps every
// multi-word label to two lines, the giant large title
// overlaps the first cards, and the non-scrolling right
// column's Menus card slides behind the floating tab bar —
// while the trigger never fired, so the single-column
// fallback never ran. At .xxLarge and up, fixed-width side
// columns and two-column layouts squeeze their labels until
// they truncate or overlap, so layouts that read this flag
// collapse to a single column and let their labels wrap
// (see TweaksView.libraryView and the keypad below).
// Default sizes are untouched.

extension DynamicTypeSize {
    /// True from .xxLarge up, including .xxxLarge and all
    /// Accessibility sizes.
    var wtIsLargeText: Bool { self >= .xxLarge }
}

// MARK: - Shared menu motion (v8.0)
//
// One motion language for every small menu in the app:
// a short ease-in-out, fast enough to never feel laggy
// and gentle enough to never bounce. Every animated
// state change uses `.animation(.wtMenu, value: <the
// state that changed>)` — never the deprecated
// value-less `.animation()` — so motion triggers only
// on real changes.

extension Animation {
    /// The app's menu animation: ease-in-out, 0.25s.
    static var wtMenu: Animation { .easeInOut(duration: 0.25) }
}

// MARK: - Liquid Glass card surface
//
// Every card in the app renders on the iOS 26 Liquid Glass
// surface — the same material as the floating tab bar — via
// this one modifier, so the look stays identical everywhere.
// The REGULAR glass variant only: no added transparency and
// no tint, so cards stay essentially solid and text keeps its
// full contrast. (The Log tab is excluded on purpose: it
// keeps its plain console appearance.)

struct WTGlassCard: ViewModifier {
    var cornerRadius: CGFloat = 12

    func body(content: Content) -> some View {
        content.background(
            Color(.secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        )
    }
}

extension View {
    /// Applies the shared Liquid Glass card surface with the
    /// given corner radius (the app's cards use 14 or 16; a
    /// radius of 999 renders a capsule).
    func wtGlassCard(cornerRadius: CGFloat = 12) -> some View {
        modifier(WTGlassCard(cornerRadius: cornerRadius))
    }
}

// MARK: - Glass page scaffolding
//
// Since v3.8 every page shares the Tweaks page's construction:
// a ScrollView holding a vertical stack of free-standing glass
// cards over the grouped background, instead of List/Form
// section containers. A former List/Form section maps to one
// WTSectionCard: the section header becomes a small caption
// above the card (the "Sections" / "Menus" label style), the
// rows live inside the card, and the section footer becomes a
// caption below it.

// MARK: - Landscape tab-bar clearance (v8.0 fix round 4, item 18)
//
// Every scrolling page ends with a clear spacer so the last
// card can scroll above the floating tab bar. In portrait
// the existing spacers already clear it, so portrait keeps
// its exact values. In landscape (compact vertical size
// class) the viewport is short, the pill covers a much
// bigger share of it, and the home-indicator safe area
// stacks underneath the pill — so landscape needs a taller
// spacer: ~50pt pill + ~21pt home indicator + breathing
// room, taller still at Large Text, where the bar itself
// grows with the scaled labels. One helper so every page
// agrees on the number; each call site passes its own
// portrait value, so portrait never changes.

enum WTTabBarClearance {
    static func height(verticalSizeClass: UserInterfaceSizeClass?, dynamicTypeSize: DynamicTypeSize, portrait portraitHeight: CGFloat) -> CGFloat {
        guard verticalSizeClass == .compact else { return portraitHeight }
        return dynamicTypeSize.wtIsLargeText ? 112 : 96
    }
}

/// The scrolling page shell: a stack of section cards over the
/// system grouped background, with the Tweaks page's margins.
/// No logos in the background: plain grouped background only.
/// The flag theme lives in accent colors/gradients only —
/// no flag graphics anywhere in the UI.

struct WTGlassPage<Content: View>: View {
    /// Kept for call-site compatibility. No scroll animation.
    var scrollScaleEffect: Bool = false

    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                content()
                Color.clear.frame(height: 24)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color(.systemGroupedBackground))
    }
}

/// One page section as a glass card, with the section's header
/// as a caption above it and its footer as a caption below it.
/// Rows are padded inside the card; multi-row cards separate
/// their rows with Divider(), like the lists they replace.
struct WTSectionCard<Content: View>: View {
    var header: String? = nil
    var headerIcon: String? = nil
    var footer: String? = nil
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let header {
                Text(header)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
            }

            VStack(alignment: .leading, spacing: 0) {
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .buttonStyle(.plain)
            .wtGlassCard(cornerRadius: 12)

            if let footer {
                Text(footer)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - Per-tab page header (v8.0 fix)
//
// The real layout redesign: every tab opens with a text
// header block — a small-caps kicker in the language-theme
// accent, a big bold title, and a one- or two-line subtitle
// — instead of the large navigation title plus a hero card.
// Built fresh on the v7.0 material (current fonts, accent
// color, no colored chips, no gradients); only the grouping
// is Library/Sileo-like. A mascot friend may peek from the
// header's trailing side (one character per tab, passed in
// by the tab). The subtitle should reuse an existing
// translated string where one fits, so the header adds no
// new translation keys.

struct WTPageHeader: View {
    var kicker: String
    var title: String
    var subtitle: String
    var friend: MascotFriendKind? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.largeTitle.weight(.bold))
                .fixedSize(horizontal: false, vertical: true)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Manual restart guide
//
// Choosing "Restart Device" anywhere in the app (after Apply,
// after a Revert or Backup restore, after a footnote write)
// presents this guide: the app never restarts the device
// itself — iOS gives apps no way to do that — so the user
// restarts by hand. One shared copy, so every flow shows
// identical text.

enum ManualRestartGuide {
    static let title = "Restart Manually"
    static let message = "Restart manually: press Volume Up, then Volume Down, then hold the Side button until the Apple logo appears — or go to Settings > General > Shut Down, slide to power off, then turn the device back on."
}

struct RowIcon: View {
    let systemImage: String
    var color: Color = .accentColor

    var body: some View {
        Image(systemName: systemImage)
            // Scalable: .body is 17pt at default size and
            // grows with Dynamic Type, like the text it sits
            // beside. A fixed .system(size:) would not scale.
            .font(.body)
            .foregroundStyle(color)
            // minWidth, not a fixed width: at Large Text the
            // scaled icon needs more than 30pt, and a fixed
            // frame would clip it.
            .frame(minWidth: 30)
    }
}

// MARK: - Potential-supported color
//
// iOS 27.3 Beta 2 / Beta 3 / RC are labelled "Potential
// Supported" in a faded/pale green (2026-12-12) — softer than
// the full-support green, clearly not the orange partial
// label. Adaptive so it stays readable on the light card in
// light mode and pale (not neon) in dark mode. On the dark
// Sandbox banner gradient the slide uses its own fixed pale
// green instead, since this adaptive color would resolve to
// the darker light-mode value there.

extension Color {
    static var wtPotentialSupported: Color {
        Color(uiColor: UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor(red: 0.62, green: 0.88, blue: 0.66, alpha: 1)
                : UIColor(red: 0.30, green: 0.62, blue: 0.38, alpha: 1)
        })
    }
}

// MARK: - Supported releases table
//
// Renders SupportInfo.supportedReleases with the four columns
// (Version / Build / Notes / Release Date) as plain list rows.
// Used in License & Credits and on the unsupported screen.

struct SupportedReleaseRow: View {
    @EnvironmentObject private var wtLang: WTLangStore
    let release: SupportedRelease

    // iOS 27.3 Beta 2 / Beta 3 / RC (24C5049d, 24C5049f, 24C5058a,
    // 24C65): worse_query is patched from beta 2 and there is NO
    // Airlift on these builds, but the WorkFile App Data method
    // can work here — so since 2026-12-12 these rows are labelled
    // "Supported via hotd0g" in faded green (Status Bar via
    // hotd0g, partial restore runs, Tweaks locked) instead of
    // the orange partial label.
    // Every other partial row (iOS 17/18/26) really is "Only App
    // Data & Airlift" and keeps the old key and orange, untouched.
    private var partialSupportLabelKey: String {
        release.isPotentialSupported
            ? "Supported via hotd0g — Status Bar, Partial Restore; Tweaks Locked"
            : "Partially Supported — Only App Data & Airlift"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(release.version)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(release.build)
                    .font(.system(.subheadline, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            Text("\(release.notes) • \(release.releaseDate)")
                .font(.caption)
                .foregroundStyle(.secondary)
            if release.partial {
                Text(wtLang.tr(partialSupportLabelKey))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(release.isPotentialSupported ? Color.wtPotentialSupported : Color.orange)
            }
        }
        .padding(.vertical, 2)
    }
}
