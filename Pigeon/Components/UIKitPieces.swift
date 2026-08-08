import SwiftUI

// MARK: Outlined button — 1px accent (or divider) outline on transparent, no fill.
struct OutlinedButton: View {
    enum Kind { case accent, neutral }
    let title: String
    var icon: String? = nil
    var kind: Kind = .accent
    var fullWidth: Bool = false
    var enabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: { if enabled { action() } }) {
            HStack(spacing: 6) {
                if let icon { Image(systemName: icon).font(.system(size: 11, weight: .regular)) }
                Text(title.uppercased())
                    .font(Typeface.body(11))
                    .tracking(1.4)
            }
            .monospacedDigit()
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .padding(.vertical, 11)
            .padding(.horizontal, DS.Space.s4)
            .foregroundStyle(stroke)
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.md)
                    .stroke(stroke, lineWidth: 1)
            )
        }
        .buttonStyle(PressTintStyle())
        .opacity(enabled ? 1 : 0.45)
        .disabled(!enabled)
    }

    private var stroke: Color { kind == .accent ? DS.Palette.accent : DS.Palette.divider }
}

/// Adds the pressed accent tint from the design system.
struct PressTintStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.md)
                    .fill(configuration.isPressed ? DS.Palette.accentTint : .clear)
            )
    }
}

/// Underlined text link in accent-700 (light grounds) or accent-400 (dark).
struct TextLink: View {
    let title: String
    var color: Color = DS.Palette.accent700
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Typeface.body(12))
                .underline(true, pattern: .solid)
                .foregroundStyle(color)
        }
        .buttonStyle(.plain)
    }
}

// MARK: Accent rule — a short horizontal stroke used under headings.
struct AccentRule: View {
    var width: CGFloat = 44
    var body: some View {
        Rectangle().fill(DS.Palette.accent).frame(width: width, height: 1)
    }
}

// MARK: Hairline divider.
struct Hairline: View {
    var color: Color = DS.Palette.divider
    var body: some View { Rectangle().fill(color).frame(height: 1) }
}

// MARK: Matted plate — image inside a surface mat with a divider outline.
struct Plate: View {
    var width: CGFloat
    var height: CGFloat
    var image: Image? = nil
    var body: some View {
        let content = Group {
            if let image {
                image.resizable().aspectRatio(contentMode: .fill)
            } else {
                StripePlaceholder()
            }
        }
        content
            .frame(width: width, height: height)
            .clipped()
            .saturation(0.82)
            .contrast(1.05)
            .padding(6)
            .background(DS.Palette.surface)
            .overlay(Rectangle().stroke(DS.Palette.divider, lineWidth: 1))
    }
}

/// Diagonal-stripe stand-in for unsupplied photographs (kept inside the mat).
struct StripePlaceholder: View {
    var body: some View {
        GeometryReader { geo in
            Canvas { ctx, size in
                let step: CGFloat = 12
                var x = -size.height
                while x < size.width {
                    var p = Path()
                    p.move(to: CGPoint(x: x, y: 0))
                    p.addLine(to: CGPoint(x: x + size.height, y: size.height))
                    p.addLine(to: CGPoint(x: x + size.height + 6, y: size.height))
                    p.addLine(to: CGPoint(x: x + 6, y: 0))
                    p.closeSubpath()
                    ctx.fill(p, with: .color(Color(hex: 0xD9D3C9)))
                    x += step
                }
            }
            .background(Color(hex: 0xE3DED5))
            .frame(width: geo.size.width, height: geo.size.height)
            .overlay(alignment: .bottom) {
                Kicker(text: "photograph enclosed", color: DS.Palette.neutral600, size: 7, tracking: 1.0)
                    .padding(.bottom, 5)
            }
        }
    }
}

// MARK: Ghost numeral — an oversized faint accent figure pinned behind content.
struct GhostNumeral: View {
    let numeral: String
    var opacity: Double = 0.12
    var body: some View {
        Text(numeral)
            .font(Typeface.heading(260, weight: .light))
            .foregroundStyle(DS.Palette.accent.opacity(opacity))
            .allowsHitTesting(false)
    }
}
