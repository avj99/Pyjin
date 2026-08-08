import SwiftUI

/// The one custom component: a single reusable bird drawn from primitives at a
/// 56×44 base box, scaled. Anatomy and motion taken verbatim from the handoff
/// (`Bird.dc.html`). It doubles as the in-flight progress marker.
struct PigeonBird: View {
    /// Multiplier on the 56×44 base. 0.45 marker, 0.7 small, 1.3 card, 2–3 hero.
    var scale: CGFloat = 1
    /// Wings flap + body bobs. Off for static widget frames.
    var animated: Bool = true

    @State private var wingAngle: Double = -42
    @State private var bob: CGFloat = 0

    private let base = CGSize(width: 56, height: 44)

    var body: some View {
        bird
            .scaleEffect(scale, anchor: .center)
            .frame(width: base.width * scale, height: base.height * scale)
            .onAppear(perform: startMotion)
    }

    private var bird: some View {
        ZStack(alignment: .topLeading) {
            // tail — rotated −13°
            RoundedRectangle(cornerRadius: 1.5)
                .fill(DS.Palette.neutral500)
                .frame(width: 17, height: 10)
                .rotationEffect(.degrees(-13), anchor: .center)
                .place(x: 0, y: 16, w: 17, h: 10)

            // body
            Ellipse()
                .fill(DS.Palette.neutral600)
                .place(x: 10, y: 14, w: 32, h: 22)

            // carried letter — under the belly, rotated −6°
            RoundedRectangle(cornerRadius: 1)
                .fill(DS.Palette.paper)
                .overlay(
                    RoundedRectangle(cornerRadius: 1)
                        .stroke(Color.black.opacity(0.35), lineWidth: 1)
                )
                .frame(width: 21, height: 12)
                .rotationEffect(.degrees(-6), anchor: .center)
                .place(x: 16, y: 29, w: 21, h: 12)

            // head
            Circle()
                .fill(Color(hex: 0x8A8686))
                .place(x: 33, y: 4, w: 17, h: 17)

            // eye
            Circle()
                .fill(DS.Palette.ink)
                .place(x: 41, y: 10, w: 3, h: 3)

            // beak — triangle pointing right
            BeakShape()
                .fill(DS.Palette.accent)
                .place(x: 48, y: 12, w: 8, h: 5)

            // wing — flaps about its shoulder (22%/28% of its box)
            Ellipse()
                .fill(DS.Palette.neutral700)
                .frame(width: 27, height: 15)
                .rotationEffect(.degrees(wingAngle), anchor: UnitPoint(x: 0.22, y: 0.28))
                .place(x: 13, y: 10, w: 27, h: 15)
        }
        .frame(width: base.width, height: base.height, alignment: .topLeading)
        .offset(y: bob)
    }

    private func startMotion() {
        guard animated else { return }
        withAnimation(.easeInOut(duration: 0.38).repeatForever(autoreverses: true)) {
            wingAngle = 16
        }
        withAnimation(.easeInOut(duration: 0.76).repeatForever(autoreverses: true)) {
            bob = -2
        }
    }
}

private struct BeakShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.midY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

private extension View {
    /// Positions a base-box element by its top-left origin inside a topLeading ZStack.
    func place(x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat) -> some View {
        self.frame(width: w, height: h)
            .offset(x: x, y: y)
    }
}
