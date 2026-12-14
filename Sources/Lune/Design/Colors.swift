import SwiftUI
import UIKit

// Ona colour system
// Three jobs, three sets:
//   • Neutrals carry the page (background, card, text).
//   • One tint (plum) marks everything you can tap.
//   • Phase colours only say where you are in your cycle.
// Every token has a dark-mode twin; all text colours pass 4.5:1 on background and card.

extension Color {
    // MARK: Neutrals
    static let lCream  = Color(light: "F5F0E8", dark: "17141A")   // background
    static let lPaper  = Color(light: "FAF6EF", dark: "221E25")   // cards, sheets' inner surfaces: close to the page, edged by `surface()`
    static let lCream2 = Color(light: "E9E3DA", dark: "2C2730")   // subtle fill: segmented tracks, wells
    static let lInk    = Color(light: "231F1B", dark: "F2ECE4")   // primary text
    static let lInk2   = Color(light: "5E554B", dark: "B8AEA3")   // secondary text
    static let lInk3   = Color(light: "736A5F", dark: "978D82")   // tertiary text, captions
    static let lRule   = Color(lightRGBA: (35, 31, 27, 0.10), darkRGBA: (242, 236, 228, 0.12))
    static let lRuleStrong = Color(lightRGBA: (35, 31, 27, 0.14), darkRGBA: (242, 236, 228, 0.18))

    // MARK: Depth — the two-line edge and raised controls (see Atoms.swift)
    /// The light inner hairline of a surface's two-line edge.
    static let lHighlight   = Color(lightRGBA: (255, 255, 255, 0.6), darkRGBA: (255, 255, 255, 0.05))
    // Light mode is kept as quiet as dark mode reads: a near-flat fill, a hairline edge,
    // and only a 1 pt shadow line. Dark-mode shadows don't show, so light gets almost none.
    static let lRaisedTop    = Color(light: "FBF8F2", dark: "2D2831")
    static let lRaisedBottom = Color(light: "F4EFE6", dark: "231F26")
    static let lRaisedShadow = Color(lightRGBA: (35, 31, 27, 0.05), darkRGBA: (0, 0, 0, 0.0))
    static let lRaisedEdge   = Color(lightRGBA: (35, 31, 27, 0.12), darkRGBA: (242, 236, 228, 0.12))
    /// Laid over the page paper to make the Today header one step lighter than the page:
    /// it reads as its own band without a colour, leaving phase colour to the gauge and moon.
    static let lHeaderLift   = Color(lightRGBA: (255, 255, 255, 0.5), darkRGBA: (255, 255, 255, 0.06))

    // MARK: Tint — interactive elements only
    static let lPlum     = Color(light: "7A4F6E", dark: "D3A6C6")
    static let lPlumDeep = Color(light: "5C3653", dark: "E4C3DA")   // pressed
    static let lPlumTop        = Color(light: "83577A", dark: "DDB3D0")   // raised plum gradient
    static let lPlumBottom     = Color(light: "6F4664", dark: "C99CBD")
    static let lPlumPressedTop = Color(light: "6D4462", dark: "C394B6")   // selected: pressed in
    static let lPlumPressedBottom = Color(light: "7E5273", dark: "D3A6C6")
    static let lPlumEdge       = Color(light: "5C3653", dark: "B48AA8")
    /// Text and icons drawn on a plum fill.
    static let lOnPlum   = Color(light: "F5F0E8", dark: "17141A")

    // MARK: Legacy accents
    // Still used by onboarding, settings and recipe detail. New screens should not use them:
    // phase identity comes from `phase(named:)`, interaction from `lPlum`.
    static let lTerracotta     = Color(hex: "c9856b")
    static let lTerracottaDeep = Color(hex: "a86a52")
    static let lSage           = Color(hex: "8a9a7a")
    static let lSageDeep       = Color(hex: "6e8262")
    static let lRed            = Color(light: "9A4A3E", dark: "E58A7E")   // errors

    // MARK: Phase identity
    /// The phase's own colour: moon, progress bar, widgets. Never for buttons.
    static func phase(named name: String) -> Color {
        switch name {
        case "Menstrual":  return Color(light: "A3443A", dark: "E58A7E")
        case "Follicular": return Color(light: "557346", dark: "A3C192")
        case "Ovulatory":  return Color(light: "98561A", dark: "E7A35A")
        default:           return Color(light: "56608A", dark: "A7B0D6")   // Luteal: dusk blue, the one cool phase, so it never reads as ovulation
        }
    }

    /// A quiet wash of the phase colour: the Today food tiles and the generator's context chips.
    static func phaseBand(named name: String) -> Color {
        switch name {
        case "Menstrual":  return Color(light: "EBDBD3", dark: "342428")
        case "Follicular": return Color(light: "E2E1D5", dark: "2B2C2B")
        case "Ovulatory":  return Color(light: "EEDFCB", dark: "342823")
        default:           return Color(light: "E4E1E6", dark: "2D2B36")   // Luteal
        }
    }

    // MARK: Initialisers
    init(hex: String) {
        self.init(uiColor: UIColor(hex: hex))
    }

    init(light: String, dark: String) {
        let l = UIColor(hex: light), d = UIColor(hex: dark)
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? d : l })
    }

    init(lightRGBA l: (Int, Int, Int, Double), darkRGBA d: (Int, Int, Int, Double)) {
        let lc = UIColor(red: CGFloat(l.0) / 255, green: CGFloat(l.1) / 255, blue: CGFloat(l.2) / 255, alpha: l.3)
        let dc = UIColor(red: CGFloat(d.0) / 255, green: CGFloat(d.1) / 255, blue: CGFloat(d.2) / 255, alpha: d.3)
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dc : lc })
    }
}

extension UIColor {
    convenience init(hex: String) {
        let h = hex.trimmingCharacters(in: .alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: h).scanHexInt64(&int)
        guard h.count == 6 else {
            self.init(red: 0, green: 0, blue: 0, alpha: 1)
            return
        }
        self.init(red: CGFloat((int >> 16) & 0xFF) / 255,
                  green: CGFloat((int >> 8) & 0xFF) / 255,
                  blue: CGFloat(int & 0xFF) / 255,
                  alpha: 1)
    }
}

// MARK: - Appearance
/// The user's light/dark choice, stored in UserDefaults under "appearance".
/// Applied to the app's windows (see RootView), so every sheet follows it and
/// System hands control back to the phone's setting.
enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "System"
        case .light:  return "Light"
        case .dark:   return "Dark"
        }
    }

    var interfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system: return .unspecified
        case .light:  return .light
        case .dark:   return .dark
        }
    }

    @MainActor
    func apply() {
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.overrideUserInterfaceStyle = interfaceStyle
            }
        }
    }
}
