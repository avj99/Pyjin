import SwiftUI
import SwiftData

struct ReleasedScreen: View {
    let letterID: UUID
    @Environment(AppModel.self) private var app
    @Query private var letters: [StoredLetter]
    @State private var launched = false
    private let user = UserStore.shared

    private var letter: StoredLetter? { letters.first { $0.id == letterID } }

    var body: some View {
        ZStack {
            DS.Palette.bg.ignoresSafeArea()
            GhostNumeral(numeral: "2", opacity: 0.10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .offset(x: 14, y: -60)

            if let l = letter {
                VStack(spacing: 0) {
                    Spacer()
                    PigeonBird(scale: 2)
                        .scaleEffect(launched ? 1 : 0.72)
                        .offset(x: launched ? 0 : -30, y: launched ? 0 : 26)
                        .opacity(launched ? 1 : 0)
                        .padding(.bottom, DS.Space.s6)

                    Rise(delay: 0.3) { Kicker(text: "Released at \(releasedTime(l))", color: DS.Palette.accent700, size: 10, tracking: 2.0) }
                    Rise(delay: 0.4) {
                        VStack(spacing: 2) {
                            Text("It is out of").font(Typeface.heading(44, weight: .light))
                            Text("your hands.").font(Typeface.heading(44, weight: .light)).italic().foregroundStyle(DS.Palette.accent700)
                        }.padding(.top, DS.Space.s3)
                    }
                    Rise(delay: 0.5) { AccentRule().padding(.vertical, DS.Space.s4) }
                    Rise(delay: 0.6) {
                        Text("\(pagesWord(l)) to \(l.correspondentName.firstName) in \(l.correspondentCity), \(FlightMath.kmText(l.distanceKm)) away. It should land in \(FlightMath.durationText(totalHours: l.totalHours, compressed: user.deliveryCompressed)) — and you can still catch the bird with a postscript for twenty minutes.")
                            .font(Typeface.body(13)).multilineTextAlignment(.center).lineSpacing(4)
                            .foregroundStyle(DS.Palette.neutral700).frame(maxWidth: 300)
                    }
                    Spacer()
                    Rise(delay: 0.7) {
                        VStack(spacing: DS.Space.s3) {
                            OutlinedButton(title: "Watch its flight", kind: .accent) {
                                app.path[app.path.count - 1] = .transit(letterID: l.id)
                            }
                            TextLink(title: "Back to the mailbox") { app.popToRoot() }
                        }
                    }.padding(.bottom, DS.Space.s6)
                }
                .padding(.horizontal, 34)
            }
        }
        .bareNavigation()
        .onAppear {
            withAnimation(.timingCurve(0.3, 0.7, 0.4, 1, duration: 1.5)) { launched = true }
        }
    }

    private func releasedTime(_ l: StoredLetter) -> String {
        guard let r = l.releasedAt else { return l.postmarkTime }
        let f = DateFormatter(); f.dateFormat = "HH:mm"; return f.string(from: r)
    }
    private func pagesWord(_ l: StoredLetter) -> String { l.pageCount >= 2 ? "\(l.pageCount) pages" : "One page" }
}
