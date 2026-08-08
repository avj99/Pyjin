import SwiftUI
import SwiftData

struct TransitScreen: View {
    let letterID: UUID
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Query private var letters: [StoredLetter]
    @State private var checkingWeather = false
    private let user = UserStore.shared

    private var letter: StoredLetter? { letters.first { $0.id == letterID } }

    var body: some View {
        ZStack {
            DS.Palette.bg.ignoresSafeArea()
            if let l = letter {
                TimelineView(.periodic(from: .now, by: 30)) { _ in
                    content(l)
                }
            }
        }
        .bareNavigation()
        .task {
            if let l = letter { await checkWeather(l) }
        }
    }

    private func content(_ l: StoredLetter) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                BackBar(label: "Mailbox", trailing: "IN FLIGHT") { app.pop() }
                    .padding(.bottom, DS.Space.s6)

                Kicker(text: "\(l.direction == .incoming ? "From" : "To") \(l.correspondentName.firstName) · \(l.correspondentCity)", color: DS.Palette.neutral600, size: 9, tracking: 1.6)
                Text(l.etaText(compressed: user.deliveryCompressed))
                    .font(Typeface.heading(44, weight: .light)).monospacedDigit()
                    .padding(.top, DS.Space.s2)
                Text(l.direction == .incoming ? "It is coming the whole way to you — nothing to do but wait." : "She cannot read it sooner, and that is the point.")
                    .font(Typeface.body(13)).foregroundStyle(DS.Palette.neutral700).padding(.top, DS.Space.s1)

                // Map + attached stat strip
                VStack(spacing: 0) {
                    RouteMap(p0: CGPoint(x: 46, y: 168), p1: CGPoint(x: 170, y: 96), p2: CGPoint(x: 300, y: 44),
                             designSize: CGSize(width: 346, height: 210),
                             progress: l.progress(),
                             originLabel: user.loftCity, destLabel: l.correspondentCity)
                        .frame(height: 210)
                        .background(DS.Palette.surface)
                        .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).stroke(DS.Palette.divider, lineWidth: 1))

                    statStrip(l)
                }
                .padding(.top, DS.Space.s6)

                if l.direction == .outgoing {
                    notePanel(l).padding(.top, DS.Space.s4)
                } else {
                    incomingNote.padding(.top, DS.Space.s4)
                }
            }
            .padding(.horizontal, DS.Space.s6)
            .padding(.bottom, DS.Space.s8)
        }
    }

    private func statStrip(_ l: StoredLetter) -> some View {
        let flown = l.distanceKm * l.progress()
        return HStack(spacing: 0) {
            statCell("Flown", FlightMath.kmText(flown))
            Divider().frame(height: 40)
            statCell("Released", timeString(l.releasedAt))
            Divider().frame(height: 40)
            statCell("Pages", "\(l.pageCount)")
        }
        .padding(.vertical, DS.Space.s3)
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).stroke(DS.Palette.divider, lineWidth: 1))
    }

    private func statCell(_ label: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Kicker(text: label, color: DS.Palette.neutral600, size: 8.5, tracking: 1.2)
            Text(value).font(Typeface.heading(21, weight: .medium)).monospacedDigit()
        }
        .frame(maxWidth: .infinity)
    }

    private func notePanel(_ l: StoredLetter) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.s2) {
            Text("Sealed. A postscript can still catch this pigeon for another twenty minutes.")
                .font(Typeface.body(13)).foregroundStyle(DS.Palette.neutral700).lineSpacing(4)
            TextLink(title: "ADD A POSTSCRIPT") { app.go(.compose(recipientLetterID: l.id)) }
        }
        .padding(DS.Space.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).stroke(DS.Palette.divider, lineWidth: 1))
    }

    private var incomingNote: some View {
        Text("When it lands you'll get one knock, and you can write back the same way.")
            .font(Typeface.body(13)).foregroundStyle(DS.Palette.neutral700).lineSpacing(4)
            .padding(DS.Space.s3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).stroke(DS.Palette.divider, lineWidth: 1))
    }

    private func timeString(_ d: Date?) -> String {
        guard let d else { return "—" }
        let f = DateFormatter(); f.dateFormat = "HH:mm"; return f.string(from: d)
    }

    private func checkWeather(_ l: StoredLetter) async {
        guard l.state == .inFlight else { return }
        checkingWeather = true
        defer { checkingWeather = false }
        if let storm = await WeatherService.stormOnRoute(for: l, loft: user.loftCoordinate) {
            l.state = .grounded
            l.heldReason = storm.reason
            try? context.save()
            app.path[app.path.count - 1] = .delayed(letterID: l.id)
        }
    }
}
