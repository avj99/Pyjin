import SwiftUI
import SwiftData

struct ArrivalScreen: View {
    let letterID: UUID
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Query private var letters: [StoredLetter]

    @State private var landed = false
    private let user = UserStore.shared

    private var letter: StoredLetter? { letters.first { $0.id == letterID } }

    var body: some View {
        ZStack {
            DS.Palette.bg.ignoresSafeArea()
            GhostNumeral(numeral: "1", opacity: 0.10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .offset(x: 14, y: -60)

            if let l = letter {
                VStack(spacing: 0) {
                    Spacer()
                    PigeonBird(scale: 3)
                        .scaleEffect(landed ? 1 : 0.9)
                        .offset(y: landed ? 0 : -40)
                        .opacity(landed ? 1 : 0)
                        .padding(.bottom, DS.Space.s6)

                    Rise(delay: 0.25) { Kicker(text: "A pigeon has landed", color: DS.Palette.accent700, size: 10, tracking: 2.0) }
                    Rise(delay: 0.35) {
                        VStack(spacing: 2) {
                            Text("\(l.correspondentName.firstName) wrote to you").font(Typeface.heading(44, weight: .light))
                            Text("from \(l.correspondentCity)").font(Typeface.heading(44, weight: .light)).italic()
                                .foregroundStyle(DS.Palette.accent700)
                        }
                        .multilineTextAlignment(.center)
                        .padding(.top, DS.Space.s3)
                    }
                    Rise(delay: 0.5) { AccentRule().padding(.vertical, DS.Space.s4) }
                    Rise(delay: 0.6) {
                        Text("Left \(l.postmarkDate.replacingOccurrences(of: "·", with: " ")), \(l.postmarkTime) · \(FlightMath.kmText(l.distanceKm)). \(hoursSentence(l)), and it waited for you.")
                            .font(Typeface.body(13)).multilineTextAlignment(.center).lineSpacing(4)
                            .foregroundStyle(DS.Palette.neutral700).frame(maxWidth: 300)
                    }
                    Spacer()
                    Rise(delay: 0.7) {
                        VStack(spacing: DS.Space.s3) {
                            OutlinedButton(title: "Take the letter", kind: .accent) { open(l) }
                            TextLink(title: "Let it wait a while") { app.pop() }
                        }
                    }
                    .padding(.bottom, DS.Space.s6)
                }
                .padding(.horizontal, 34)
            }
        }
        .bareNavigation()
        .overlay(alignment: .topLeading) {
            BackBar(label: "Mailbox") { app.pop() }
                .padding(.horizontal, DS.Space.s6).padding(.top, DS.Space.s2)
        }
        .onAppear {
            withAnimation(.timingCurve(0.2, 0.9, 0.3, 1, duration: 0.8)) { landed = true }
        }
    }

    private func hoursSentence(_ l: StoredLetter) -> String {
        "\(FlightMath.durationText(totalHours: l.totalHours, compressed: user.deliveryCompressed)) in the air"
    }

    private func open(_ l: StoredLetter) {
        l.state = .kept
        l.keptAt = Date()
        try? context.save()
        app.go(.letter(letterID: l.id))
    }
}

/// Staggered "rise" — content fades and slides up 14pt.
struct Rise<Content: View>: View {
    let delay: Double
    @ViewBuilder var content: () -> Content
    @State private var shown = false
    var body: some View {
        content()
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 14)
            .onAppear {
                withAnimation(.easeOut(duration: 0.6).delay(delay)) { shown = true }
            }
    }
}
