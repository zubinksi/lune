import SwiftUI

// MARK: - Eyebrow
struct Eyebrow: View {
    let text: String
    var color: Color = .lInk3

    init(_ text: String, color: Color = .lInk3) {
        self.text = text
        self.color = color
    }

    var body: some View {
        Text(text.uppercased())
            .font(LFont.mono(10.5, weight: .medium))
            .tracking(1.5)
            .foregroundColor(color)
    }
}

// MARK: - Display headline
struct DisplayText: View {
    var size: CGFloat = 38
    var italic: Bool = false
    var alignment: TextAlignment = .leading
    let content: () -> Text

    var body: some View {
        content()
            .font(LFont.display(size, italic: italic))
            .tracking(-0.4)
            .lineSpacing(size * 0.05)
            .multilineTextAlignment(alignment)
            .foregroundColor(.lInk)
    }
}

// Convenience for plain string displays
struct DisplayLabel: View {
    let text: String
    var size: CGFloat = 38
    var italic: Bool = false
    var color: Color = .lInk

    var body: some View {
        Text(text)
            .font(LFont.display(size, italic: italic))
            .tracking(-0.4)
            .foregroundColor(color)
    }
}

// MARK: - Body
struct BodyText: View {
    let text: String
    var size: CGFloat = 15
    var color: Color = .lInk2
    var alignment: TextAlignment = .leading

    var body: some View {
        Text(text)
            .font(LFont.body(size))
            .tracking(-0.1)
            .lineSpacing(size * 0.55 * 0.4)
            .multilineTextAlignment(alignment)
            .foregroundColor(color)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Depth
// Flat surfaces (cards, tiles, fields) carry a two-line edge: a dark hairline outside,
// a light hairline inside. Only controls are raised: pills, chips, round buttons and
// the main actions. A selected control looks pressed in, in plum.

enum RaisedStyle { case neutral, plum, pressed }

struct RaisedBackground<S: InsettableShape>: View {
    let shape: S
    var style: RaisedStyle = .neutral

    var body: some View {
        switch style {
        case .neutral:
            shape
                .fill(LinearGradient(colors: [.lRaisedTop, .lRaisedBottom], startPoint: .top, endPoint: .bottom)
                    .shadow(.inner(color: .lHighlight, radius: 0, x: 0, y: 1)))
                .overlay(shape.strokeBorder(Color.lRaisedEdge, lineWidth: 1))
                .shadow(color: .black.opacity(0.07), radius: 0, x: 0, y: 1)
                .shadow(color: .black.opacity(0.08), radius: 2, x: 0, y: 1)
        case .plum:
            shape
                .fill(LinearGradient(colors: [.lPlumTop, .lPlumBottom], startPoint: .top, endPoint: .bottom)
                    .shadow(.inner(color: .white.opacity(0.22), radius: 0, x: 0, y: 1)))
                .overlay(shape.strokeBorder(Color.lPlumEdge, lineWidth: 1))
                .shadow(color: .black.opacity(0.08), radius: 0, x: 0, y: 1)
                .shadow(color: Color.lPlumEdge.opacity(0.35), radius: 3, x: 0, y: 2)
        case .pressed:
            shape
                .fill(LinearGradient(colors: [.lPlumPressedTop, .lPlumPressedBottom], startPoint: .top, endPoint: .bottom)
                    .shadow(.inner(color: .black.opacity(0.22), radius: 2, x: 0, y: 2)))
                .overlay(shape.strokeBorder(Color.lPlumEdge, lineWidth: 1))
        }
    }
}

extension View {
    /// A raised control; `selected` presses it in, in plum.
    func raised<S: InsettableShape>(_ shape: S, selected: Bool = false) -> some View {
        background(RaisedBackground(shape: shape, style: selected ? .pressed : .neutral))
    }

    /// The raised plum of a main action.
    func raisedPlum<S: InsettableShape>(_ shape: S) -> some View {
        background(RaisedBackground(shape: shape, style: .plum))
    }

    /// A flat surface with the two-line edge.
    func surface(radius: CGFloat = 18, fill: Color = .lPaper) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return self
            .background(fill)
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.lHighlight, lineWidth: 2))
            .overlay(shape.strokeBorder(Color.lRule, lineWidth: 1))
    }
}

/// A divider with the two-line edge.
struct EdgeRule: View {
    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Color.lRule).frame(height: 1)
            Rectangle().fill(Color.lHighlight).frame(height: 1)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Primary pill button
struct PillButton: View {
    let label: String
    var variant: PillVariant = .primary
    var disabled: Bool = false
    let action: () -> Void

    enum PillVariant { case primary, secondary, ghost }

    var body: some View {
        Button(action: { if !disabled { action() } }) {
            Text(label)
                .font(LFont.body(15, weight: .medium))
                .tracking(0.2)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .foregroundColor(fgColor)
                .background {
                    switch variant {
                    case .primary:   RaisedBackground(shape: Capsule(), style: .plum)
                    case .secondary: RaisedBackground(shape: Capsule(), style: .neutral)
                    case .ghost:     Color.clear
                    }
                }
                .contentShape(Capsule())
        }
        .opacity(disabled ? 0.35 : 1)
        .buttonStyle(ScaleButtonStyle())
    }

    private var fgColor: Color {
        switch variant {
        case .primary:   return .lOnPlum
        case .secondary: return .lPlum
        case .ghost:     return .lInk2
        }
    }
}

struct ScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeInOut(duration: 0.12), value: configuration.isPressed)
    }
}

// MARK: - Chip
/// A filter chip: raised, no icon until selected, then pressed in plum with a leading tick.
struct ChipButton: View {
    let label: String
    var selected: Bool = false
    /// The smaller size used for food pills on Today.
    var compact: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: compact ? 10 : 11, weight: .semibold))
                        .transition(.scale.combined(with: .opacity))
                }
                Text(label)
                    .font(LFont.body(compact ? 13.5 : 14.5))
                    .tracking(0.05)
                    .lineLimit(1)
            }
            .padding(.horizontal, compact ? 13 : 18)
            .frame(height: compact ? 34 : 44)
            .foregroundColor(selected ? .lOnPlum : .lInk)
            .raised(Capsule(), selected: selected)
            .fixedSize()
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .animation(.easeInOut(duration: 0.15), value: selected)
    }
}

// MARK: - Small tag chip (read-only, for phase foods)
struct TagChip: View {
    let label: String
    var background: Color = .lCream
    var foreground: Color = .lInk2
    var size: CGFloat = 12

    var body: some View {
        Text(label)
            .font(LFont.body(size))
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background(background)
            .foregroundColor(foreground)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Color.lRule, lineWidth: 1))
    }
}

// MARK: - Section header
struct SectionHeader: View {
    var eyebrow: String? = nil
    var title: String? = nil
    var actionLabel: String? = nil
    var actionHandler: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 6) {
                if let e = eyebrow { Eyebrow(e) }
                if let t = title {
                    DisplayLabel(text: t, size: 22, italic: true)
                }
            }
            Spacer()
            if let label = actionLabel, let handler = actionHandler {
                Button(action: handler) {
                    Text("\(label) →")
                        .font(LFont.body(13))
                        .foregroundColor(.lInk3)
                }
            }
        }
        .padding(.bottom, 14)
    }
}

// MARK: - Rounded card background
struct CardBackground: ViewModifier {
    var radius: CGFloat = 22
    var background: Color = .lPaper
    func body(content: Content) -> some View {
        content.surface(radius: radius, fill: background)
    }
}

extension View {
    func cardStyle(radius: CGFloat = 22, background: Color = .lPaper) -> some View {
        surface(radius: radius, fill: background)
    }
}

// MARK: - Paper
/// Ona's page surface: the cream (or a phase band's wash) with real paper grain,
/// tiled from Assets.xcassets/Paper. Tiles have light and dark variants and are
/// regenerated by tools/food-images/paper.py; keep their colours in step with Colors.swift.
struct PaperBackground: View {
    /// Nil for the page; a phase name for that phase's header band.
    var phase: String? = nil

    var body: some View {
        Image(assetName)
            .resizable(resizingMode: .tile)
            .accessibilityHidden(true)
    }

    private var assetName: String {
        guard let phase else { return "paper-page" }
        switch phase {
        case "Menstrual":  return "paper-menstrual"
        case "Follicular": return "paper-follicular"
        case "Ovulatory":  return "paper-ovulatory"
        default:           return "paper-luteal"
        }
    }
}
