import SwiftUI
import SwiftData

struct DelayedScreen: View {
    let letterID: UUID
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Query private var letters: [StoredLetter]
    private let user = UserStore.shared

    private var letter: StoredLetter? { letters.first { $0.id == letterID } }

    var body: some View {
        ZStack {
            DS.Palette.bg.ignoresSafeArea()
            if let l = letter {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        BackBar(label: "Mailbox", trailing: "☔ GROUNDED") { app.pop() }
                            .padding(.bottom, DS.Space.s6)

                        Kicker(text: "From \(l.correspondentName.firstName) · \(l.correspondentCity)", color: DS.Palette.accent700, size: 9, tracking: 1.6)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Held up by").font(Typeface.heading(40, weight: .light))
                            Text("weather.").font(Typeface.heading(40, weight: .light)).italic().foregroundStyle(DS.Palette.accent700)
                        }
                        .padding(.top, DS.Space.s2)
                        AccentRule().padding(.vertical, DS.Space.s4)
                        (Text(l.heldReason.map { "\($0). " } ?? "A real storm sits across the route. ")
                            .font(Typeface.body(14)).foregroundStyle(DS.Palette.neutral700)
                        + Text("There is nothing to retry, nothing to refresh. The bird will go when the sky lets it.")
                            .font(Typeface.body(14)).foregroundStyle(DS.Palette.neutral700))
                            .lineSpacing(5)

                        DelayedMap(destLabel: l.correspondentCity.uppercased(), originLabel: user.loftCity.uppercased(),
                                   progress: l.progress())
                            .frame(height: 180)
                            .background(DS.Palette.surface)
                            .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).stroke(DS.Palette.divider, lineWidth: 1))
                            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
                            .padding(.top, DS.Space.s6)

                        statStrip(l).padding(.top, DS.Space.s3)

                        birdsLog(l).padding(.top, DS.Space.s6)

                        Text("\(l.correspondentName.firstName) has been told the letter is safe and slow. Neither of you needs to do anything.")
                            .font(Typeface.body(13)).foregroundStyle(DS.Palette.neutral700).lineSpacing(4)
                            .multilineTextAlignment(.leading)
                            .padding(DS.Space.s3)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .overlay(RoundedRectangle(cornerRadius: DS.Radius.md)
                                .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                                .foregroundStyle(Color.black.opacity(0.28)))
                            .padding(.top, DS.Space.s6)
                    }
                    .padding(.horizontal, DS.Space.s6)
                    .padding(.bottom, DS.Space.s8)
                }
            }
        }
        .bareNavigation()
        .task {
            guard let l = letter, l.state == .grounded else { return }
            if await WeatherService.hasCleared(for: l, loft: user.loftCoordinate) {
                l.state = .inFlight
                l.heldReason = nil
                try? context.save()
                app.path[app.path.count - 1] = .transit(letterID: l.id)
            }
        }
    }

    private func statStrip(_ l: StoredLetter) -> some View {
        HStack(spacing: 0) {
            cell("Was due", dateStr(l.dueAt), accent: false)
            Divider().frame(height: 40)
            cell("Now due", dateStr(l.dueAt?.addingTimeInterval(2 * 86400)), accent: true)
            Divider().frame(height: 40)
            cell("Waited", "\(waitedHours(l)) hrs", accent: false)
        }
        .padding(.vertical, DS.Space.s3)
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).stroke(DS.Palette.divider, lineWidth: 1))
    }

    private func cell(_ label: String, _ value: String, accent: Bool) -> some View {
        VStack(spacing: 4) {
            Kicker(text: label, color: accent ? DS.Palette.accent700 : DS.Palette.neutral600, size: 8.5, tracking: 1.2)
            Text(value).font(Typeface.heading(19, weight: .medium)).monospacedDigit()
                .foregroundStyle(accent ? DS.Palette.accent700 : DS.Palette.text)
        }.frame(maxWidth: .infinity)
    }

    private func birdsLog(_ l: StoredLetter) -> some View {
        let events: [(String, String)] = [
            ("\(l.postmarkDate) · \(l.postmarkTime)", "Released from \(l.correspondentCity)"),
            (nextTime(l, 0.3), "Over open country, on course"),
            (nextTime(l, 0.55), l.heldReason ?? "Grounded by a storm"),
            (nextTime(l, 0.6), "Sheltering, waiting out the weather"),
        ]
        return VStack(alignment: .leading, spacing: 0) {
            Kicker(text: "The bird's log", size: 9, tracking: 1.8).padding(.bottom, DS.Space.s2)
            ForEach(Array(events.enumerated()), id: \.offset) { _, e in
                HStack(alignment: .top, spacing: DS.Space.s2) {
                    Text(e.0).font(Typeface.body(9.5)).monospacedDigit().foregroundStyle(DS.Palette.neutral500)
                        .frame(width: 106, alignment: .leading)
                    Text(e.1).font(Typeface.body(13)).foregroundStyle(DS.Palette.text)
                }
                .padding(.vertical, 6)
            }
        }
    }

    private func waitedHours(_ l: StoredLetter) -> Int {
        guard let r = l.releasedAt else { return 0 }
        return max(0, Int(Date().timeIntervalSince(r) / 3600))
    }
    private func dateStr(_ d: Date?) -> String {
        guard let d else { return "—" }
        let f = DateFormatter(); f.dateFormat = "d MMM"; return f.string(from: d)
    }
    private func nextTime(_ l: StoredLetter, _ f: Double) -> String {
        guard let r = l.releasedAt, let due = l.dueAt else { return "—" }
        let t = r.addingTimeInterval((due.timeIntervalSince(r)) * f)
        let fmt = DateFormatter(); fmt.dateFormat = "dd MMM · HH:mm"; return fmt.string(from: t).uppercased()
    }
}

/// The delayed map: a flown accent segment, an inert remaining segment, and a
/// dashed shelter capsule around the bird where the storm grounded it.
struct DelayedMap: View {
    let destLabel: String
    let originLabel: String
    let progress: Double

    var body: some View {
        GeometryReader { geo in
            let sx = geo.size.width / 346
            let sy = geo.size.height / 180
            let m: (CGFloat, CGFloat) -> CGPoint = { CGPoint(x: $0 * sx, y: $1 * sy) }

            let dest = m(300, 36)      // Kraków (sender)
            let flownCtrl = m(210, 60)
            let ground = m(150, 104)   // where it sheltered
            let remCtrl = m(100, 122)
            let origin = m(46, 148)    // Lisbon (loft)

            ZStack {
                GridLines(pitch: 18)
                // flown (accent dashed)
                Path { $0.move(to: dest); $0.addQuadCurve(to: ground, control: flownCtrl) }
                    .stroke(DS.Palette.accent, style: StrokeStyle(lineWidth: 1, dash: [4, 5]))
                // remaining (inert)
                Path { $0.move(to: ground); $0.addQuadCurve(to: origin, control: remCtrl) }
                    .stroke(DS.Palette.neutral400, style: StrokeStyle(lineWidth: 1, dash: [2, 6]))

                // endpoints
                Circle().stroke(DS.Palette.text, lineWidth: 1.5).frame(width: 6, height: 6).position(origin)
                Circle().stroke(DS.Palette.accent, lineWidth: 1.5).frame(width: 6, height: 6).position(dest)
                Kicker(text: destLabel, color: DS.Palette.accent700, size: 8, tracking: 1.2).position(x: dest.x, y: dest.y - 14)
                Kicker(text: originLabel, color: DS.Palette.text, size: 8, tracking: 1.2).position(x: origin.x, y: origin.y + 14)

                // shelter capsule + bird
                ZStack {
                    RoundedRectangle(cornerRadius: 22)
                        .fill(Color.black.opacity(0.05))
                        .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.black.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
                        .frame(width: 64, height: 44)
                    PigeonBird(scale: 0.7)
                }
                .position(ground)
                Kicker(text: "Storm · sheltering", color: DS.Palette.neutral600, size: 7.5, tracking: 1.2)
                    .position(x: ground.x, y: ground.y + 34)
            }
        }
    }
}
