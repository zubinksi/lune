import SwiftUI

// Lune Typography
// Bundled fonts: CormorantGaramond-Light, CormorantGaramond-LightItalic, Geist-Regular, Geist-Medium,
//                GeistMono-Regular, GeistMono-Medium
// iOS fallbacks: Georgia (display) · SF Pro (body) · SF Mono (eyebrow)
//
// Every style scales with the user's text-size setting (Dynamic Type): sizes below are
// the defaults at the standard setting, anchored to the nearest system text style.

struct LFont {
    // MARK: Display — Cormorant Garamond light, generous tracking
    static func display(_ size: CGFloat, italic: Bool = false) -> Font {
        let name = italic ? "CormorantGaramond-LightItalic" : "CormorantGaramond-Light"
        if UIFont(name: name, size: size) != nil {
            return Font.custom(name, size: size, relativeTo: .title)
        }
        let fallback = Font.custom("Georgia", size: size, relativeTo: .title).weight(.light)
        return italic ? fallback.italic() : fallback
    }

    static func displayRegular(_ size: CGFloat) -> Font {
        let name = "CormorantGaramond-Regular"
        if UIFont(name: name, size: size) != nil {
            return Font.custom(name, size: size, relativeTo: .title2)
        }
        return Font.custom("Georgia", size: size, relativeTo: .title2)
    }

    // MARK: Body — Geist
    static func body(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let name: String
        switch weight {
        case .medium: name = "Geist-Medium"
        case .semibold, .bold, .heavy, .black: name = "Geist-SemiBold"
        default: name = "Geist-Regular"
        }
        if UIFont(name: name, size: size) != nil {
            return Font.custom(name, size: size, relativeTo: .body)
        }
        return Font(UIFontMetrics(forTextStyle: .body)
            .scaledFont(for: UIFont.systemFont(ofSize: size, weight: weight.uiKit)))
    }

    // MARK: Mono — Geist Mono
    static func mono(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let name = weight == .medium ? "GeistMono-Medium" : "GeistMono-Regular"
        if UIFont(name: name, size: size) != nil {
            return Font.custom(name, size: size, relativeTo: .caption)
        }
        return Font(UIFontMetrics(forTextStyle: .caption1)
            .scaledFont(for: UIFont.monospacedSystemFont(ofSize: size, weight: weight.uiKit)))
    }
}

private extension Font.Weight {
    var uiKit: UIFont.Weight {
        switch self {
        case .medium:   return .medium
        case .semibold: return .semibold
        case .bold:     return .bold
        case .heavy:    return .heavy
        case .black:    return .black
        case .light:    return .light
        default:        return .regular
        }
    }
}
