import SwiftUI

/// Type system. The Classical direction specifies Cormorant Garamond (headings)
/// and Lora (body). Those OFL fonts should be bundled for pixel-final fidelity;
/// until they are dropped into the target, we fall back to the system serif
/// (New York), which is the closest native match. `heading`/`body` are the only
/// two call sites, so swapping in the real faces is a one-line change here.
enum Typeface {
    /// Cormorant Garamond stand-in. Cormorant is never bold — display weights are
    /// light (300), interface headings medium (500).
    static func heading(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        if let name = bundled(["CormorantGaramond-Medium", "Cormorant Garamond"], weight: weight) {
            return .custom(name, fixedSize: size)
        }
        return .system(size: size, weight: weight, design: .serif)
    }

    /// Lora stand-in. Body prose, 400; italic for asides/excerpts/signatures.
    static func body(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        if let name = bundled(["Lora-Regular", "Lora"], weight: weight) {
            return .custom(name, fixedSize: size)
        }
        return .system(size: size, weight: weight, design: .serif)
    }

    private static func bundled(_ names: [String], weight: Font.Weight) -> String? {
        // Returns a real bundled family name if the OFL fonts were added.
        for n in names where UIFont(name: n, size: 12) != nil { return n }
        return nil
    }
}

// Semantic roles from the handoff "Scale as used" table.
extension Font {
    static var displayXL: Font { Typeface.heading(46, weight: .light) }      // onboarding / arrival hero
    static var display: Font   { Typeface.heading(40, weight: .light) }
    static var heroETA: Font   { Typeface.heading(44, weight: .light) }
    static var screenTitle: Font { Typeface.heading(32, weight: .medium) }
    static var cardTitle: Font { Typeface.heading(25, weight: .medium) }
    static var rowTitle: Font  { Typeface.heading(20, weight: .medium) }
    static var statFigure: Font { Typeface.heading(21, weight: .medium) }
    static var bodyProse: Font { Typeface.body(15) }
    static var bodySmall: Font { Typeface.body(13) }
    static var rowSecondary: Font { Typeface.body(11) }
}

// Kicker / button label: uppercase, tracked, tabular figures.
struct Kicker: View {
    let text: String
    var color: Color = DS.Palette.neutral600
    var size: CGFloat = 9
    var tracking: CGFloat = 1.6 // ~0.18em at 9pt
    var body: some View {
        Text(text.uppercased())
            .font(Typeface.body(size))
            .tracking(tracking)
            .monospacedDigit()
            .foregroundStyle(color)
    }
}
