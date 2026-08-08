import SwiftUI

/// The back link used at the top-left of every pushed screen: a chevron + label.
struct BackBar: View {
    let label: String
    var trailing: String? = nil
    var onBack: () -> Void

    var body: some View {
        HStack {
            Button(action: onBack) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left").font(.system(size: 12, weight: .regular))
                    Text(label).font(Typeface.body(13))
                }
                .foregroundStyle(DS.Palette.text)
            }
            .buttonStyle(.plain)
            Spacer()
            if let trailing {
                Kicker(text: trailing, color: DS.Palette.neutral600, size: 9, tracking: 1.4)
            }
        }
    }
}

/// A light screen ground with the standard horizontal padding.
struct LightScreen<Content: View>: View {
    var padding: CGFloat = DS.Space.s6
    @ViewBuilder var content: () -> Content
    var body: some View {
        ZStack { DS.Palette.bg.ignoresSafeArea() }
            .overlay(alignment: .top) {
                content().padding(.horizontal, padding)
            }
    }
}

/// A dark screen ground (onboarding, arrival, lock screen).
struct DarkGround: View {
    var body: some View { DS.Palette.darkGround.ignoresSafeArea() }
}

extension View {
    /// Hides the system nav bar; we draw our own back link.
    func bareNavigation() -> some View {
        self.navigationBarBackButtonHidden(true)
            .toolbar(.hidden, for: .navigationBar)
    }
}
