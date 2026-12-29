import SwiftUI

// Plain motion helpers. Kept so call sites compile; no animation is applied.

struct WTHeroDropIn: ViewModifier {
    var delay: Double = 0
    func body(content: Content) -> some View { content }
}

struct WTScrollReveal: ViewModifier {
    var delay: Double = 0.08
    func body(content: Content) -> some View { content }
}

struct WTMenuTopDropIn: ViewModifier {
    var delay: Double = 0
    func body(content: Content) -> some View { content }
}

struct WTScrollScaleEffect: ViewModifier {
    var enabled: Bool = false
    func body(content: Content) -> some View { content }
}

extension View {
    func wtHeroDropIn(delay: Double = 0) -> some View { modifier(WTHeroDropIn(delay: delay)) }
    func wtMenuTopDropIn(delay: Double = 0) -> some View { modifier(WTMenuTopDropIn(delay: delay)) }
    func wtScrollReveal(delay: Double = 0.08) -> some View { modifier(WTScrollReveal(delay: delay)) }
    func wtScrollScaleEffect(enabled: Bool = false) -> some View { modifier(WTScrollScaleEffect(enabled: enabled)) }
}
