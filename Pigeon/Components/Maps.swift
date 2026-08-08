import SwiftUI

/// Faint grid lines drawn on a panel ground.
struct GridLines: View {
    var pitch: CGFloat = 18
    var color: Color = Color.black.opacity(0.055)
    var body: some View {
        Canvas { ctx, size in
            var x: CGFloat = 0
            while x < size.width { ctx.stroke(Path { $0.move(to: .init(x: x, y: 0)); $0.addLine(to: .init(x: x, y: size.height)) }, with: .color(color), lineWidth: 1); x += pitch }
            var y: CGFloat = 0
            while y < size.height { ctx.stroke(Path { $0.move(to: .init(x: 0, y: y)); $0.addLine(to: .init(x: size.width, y: y)) }, with: .color(color), lineWidth: 1); y += pitch }
        }
    }
}

/// A small ringed marker with a halo and a label (onboarding loft).
struct MiniMap: View {
    let label: String
    var body: some View {
        ZStack {
            GridLines(pitch: 18, color: Color.white.opacity(0.07))
            VStack(spacing: 6) {
                ZStack {
                    Circle().fill(DS.Palette.accentHalo).frame(width: 22, height: 22)
                    Circle().stroke(DS.Palette.accent400, lineWidth: 1.5).frame(width: 9, height: 9)
                }
                Kicker(text: label, color: DS.Palette.accent400, size: 8.5, tracking: 1.4)
            }
        }
        .frame(maxWidth: .infinity)
        .overlay(Rectangle().stroke(Color.white.opacity(0.16), lineWidth: 1))
    }
}

/// A quadratic-Bézier route in a design space, with endpoint dots and the bird
/// riding the curve to a given progress fraction.
struct RouteMap: View {
    /// Control points in the design space (matches the handoff coordinates).
    var p0: CGPoint
    var p1: CGPoint
    var p2: CGPoint
    var designSize: CGSize
    var progress: Double
    var originLabel: String
    var destLabel: String
    var flownDash: Bool = true
    /// When set, draws the remaining segment inert (delayed screen).
    var remainingFromT: Double? = nil

    @State private var animatedT: Double = 0

    var body: some View {
        GeometryReader { geo in
            let sx = geo.size.width / designSize.width
            let sy = geo.size.height / designSize.height
            let map: (CGPoint) -> CGPoint = { CGPoint(x: $0.x * sx, y: $0.y * sy) }

            let a = map(p0), b = map(p1), c = map(p2)
            let markerPoint = quad(a, b, c, animatedT)

            ZStack {
                GridLines(pitch: 18)

                // Full route (accent dashed)
                QuadPath(a: a, b: b, c: c)
                    .stroke(DS.Palette.accent, style: StrokeStyle(lineWidth: 1, dash: [4, 5]))

                // Endpoints
                dot(at: a, color: DS.Palette.text, label: originLabel, above: false)
                dot(at: c, color: DS.Palette.accent, label: destLabel, above: true)

                // Bird marker riding the curve
                PigeonBird(scale: 0.7)
                    .position(markerPoint)
            }
            .onAppear {
                withAnimation(.timingCurve(0.36, 0, 0.24, 1, duration: 2.8)) {
                    animatedT = max(0, min(1, progress))
                }
            }
        }
    }

    private func dot(at p: CGPoint, color: Color, label: String, above: Bool) -> some View {
        ZStack {
            Circle().stroke(color, lineWidth: 1.5).frame(width: 6, height: 6).position(p)
            Kicker(text: label, color: color == DS.Palette.accent ? DS.Palette.accent700 : DS.Palette.text, size: 8, tracking: 1.2)
                .position(x: p.x, y: p.y + (above ? -14 : 16))
        }
    }
}

/// Quadratic Bézier point at parameter t.
func quad(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ t: Double) -> CGPoint {
    let mt = 1 - t
    let x = mt * mt * a.x + 2 * mt * t * b.x + t * t * c.x
    let y = mt * mt * a.y + 2 * mt * t * b.y + t * t * c.y
    return CGPoint(x: x, y: y)
}

struct QuadPath: Shape {
    var a: CGPoint, b: CGPoint, c: CGPoint
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: a)
        p.addQuadCurve(to: c, control: b)
        return p
    }
}
