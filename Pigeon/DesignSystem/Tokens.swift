import SwiftUI

/// Classical design-system tokens (turn 2). Source of truth mirrors
/// `_ds/classical-…/styles.css` from the handoff. Color is stroke, never fill.
enum DS {

    // MARK: Color
    enum Palette {
        static let bg          = Color(hex: 0xF3F2F2) // app ground
        static let surface     = Color(hex: 0xEAE9E9) // map panels, mats
        static let paper       = Color(hex: 0xF8F4F4) // letter sheet, compose ground (neutral-100)
        static let text        = Color(hex: 0x201F1D) // primary text
        static let neutral700  = Color(hex: 0x605D5D) // secondary prose
        static let neutral600  = Color(hex: 0x7D7979) // kickers, metadata
        static let neutral500  = Color(hex: 0x9B9797) // dates, tertiary
        static let neutral400  = Color(hex: 0xBAB6B6) // inert route segment
        static let ink         = Color(hex: 0x2D2B2B) // body ink (neutral-900)
        static let accent      = Color(hex: 0xB68235) // strokes, rules, marker dot
        static let accent400   = Color(hex: 0xE1AD66) // accent text on dark grounds
        static let accent700   = Color(hex: 0x7D5411) // accent text on light grounds
        static let darkGround  = Color(hex: 0x241F1C) // onboarding, lock screen

        static let divider      = Color.black.opacity(0.16) // rgba(32,31,29,.16) ≈ ink 16%
        static let dividerLight = Color.black.opacity(0.10)
        static let accentTint   = Color(hex: 0xB68235).opacity(0.12) // pressed tint
        static let accentHalo   = Color(hex: 0xB68235).opacity(0.16)
    }

    // MARK: Spacing (density 1.15×)
    enum Space {
        static let s1: CGFloat = 4.6
        static let s2: CGFloat = 9.2
        static let s3: CGFloat = 13.8
        static let s4: CGFloat = 18.4
        static let s6: CGFloat = 27.6
        static let s8: CGFloat = 36.8
    }

    // MARK: Radius
    enum Radius {
        static let sm: CGFloat = 2
        static let md: CGFloat = 4
        static let lg: CGFloat = 7
        static let widget: CGFloat = 14
        static let pill: CGFloat = 22
    }

    // MARK: Device canvas (iPhone 16 Pro logical)
    enum Canvas {
        static let width: CGFloat = 402
        static let height: CGFloat = 874
    }
}

extension Color {
    init(hex: UInt, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}
