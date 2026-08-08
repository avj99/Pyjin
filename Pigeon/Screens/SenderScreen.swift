import SwiftUI
import SwiftData

struct SenderScreen: View {
    let senderName: String
    @Environment(AppModel.self) private var app
    @Query private var letters: [StoredLetter]

    private var kept: [StoredLetter] {
        letters.filter { $0.correspondentName == senderName && $0.state == .kept }
            .sorted { $0.postmarkDate > $1.postmarkDate }
    }
    private var first: StoredLetter? { kept.first }

    var body: some View {
        ZStack {
            DS.Palette.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    BackBar(label: "Mailbox") { app.pop() }
                        .padding(.bottom, DS.Space.s4)

                    HStack(alignment: .top, spacing: DS.Space.s3) {
                        Plate(width: 58, height: 72, image: first?.portrait.flatMap { UIImage(data: $0) }.map { Image(uiImage: $0) })
                        VStack(alignment: .leading, spacing: 6) {
                            Text(senderName).font(Typeface.heading(30, weight: .medium))
                            Kicker(text: "\(first?.correspondentCity ?? "") · \(FlightMath.kmText(first?.distanceKm ?? 0))",
                                   color: DS.Palette.neutral600, size: 9, tracking: 1.4)
                            Kicker(text: "\(kept.count) kept", color: DS.Palette.accent700, size: 9, tracking: 1.4)
                        }
                        Spacer()
                    }
                    .padding(.bottom, DS.Space.s4)
                    Hairline(color: DS.Palette.dividerLight)

                    ForEach(Array(kept.enumerated()), id: \.element.id) { idx, l in
                        if idx > 0 { Hairline(color: DS.Palette.dividerLight) }
                        Button { app.go(.letter(letterID: l.id)) } label: { row(l) }
                            .buttonStyle(.plain)
                    }

                    OutlinedButton(title: "Write to \(senderName.firstName)", kind: .accent, fullWidth: true) {
                        if let l = first { app.go(.compose(recipientLetterID: l.id)) }
                    }
                    .padding(.top, DS.Space.s6)
                }
                .padding(.horizontal, DS.Space.s6)
                .padding(.bottom, DS.Space.s8)
            }
        }
        .bareNavigation()
    }

    private func row(_ l: StoredLetter) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                Text(l.title).font(Typeface.heading(20, weight: .medium)).foregroundStyle(DS.Palette.text)
                Text(l.pages.first ?? "").font(Typeface.body(13)).foregroundStyle(DS.Palette.neutral700)
                    .lineSpacing(4).lineLimit(2)
            }
            Spacer()
            Text(l.postmarkDate.replacingOccurrences(of: "·", with: " "))
                .font(Typeface.body(9)).monospacedDigit().foregroundStyle(DS.Palette.neutral500)
        }
        .padding(.vertical, 20)
    }
}
