import Foundation
import SwiftData
import CoreLocation

/// Seeds the canonical prototype content on first launch so the mailbox has
/// something to show: a letter that just landed, letters in the air, one
/// grounded by weather, and a shelf of kept letters.
enum SeedData {
    static func seedIfNeeded(_ context: ModelContext) {
        let existing = try? context.fetch(FetchDescriptor<StoredLetter>())
        guard (existing?.isEmpty ?? true) else { return }

        let paris   = CLLocationCoordinate2D(latitude: 48.8566, longitude: 2.3522)
        let belgrade = CLLocationCoordinate2D(latitude: 44.7866, longitude: 20.4489)
        let krakow  = CLLocationCoordinate2D(latitude: 50.0647, longitude: 19.9450)
        let now = Date()

        // 1) Just landed — Mara's letter, waiting to be opened.
        let landed = StoredLetter(
            direction: .incoming, state: .landed,
            correspondentName: "Mara Lindqvist", correspondentCity: "Paris", correspondentCountry: "France",
            coordinate: paris, distanceKm: 1452, totalHours: 9,
            releasedAt: now.addingTimeInterval(-9 * 3600), dueAt: now.addingTimeInterval(-30),
            title: "The market by the canal",
            pages: [page1, page2],
            pageCount: 2,
            postmarkCity: "Paris", postmarkDate: "02·08", postmarkTime: "09:14",
            enclosureCaption: "The canal, Thursday, before the rain came back."
        )

        // 2) In flight — yours to Mara, ~4.9 hrs left (Transit hero).
        let toMara = StoredLetter(
            direction: .outgoing, state: .inFlight,
            correspondentName: "Mara", correspondentCity: "Paris", correspondentCountry: "France",
            coordinate: paris, distanceKm: 1452, totalHours: 9,
            releasedAt: now.addingTimeInterval(-4.1 * 3600), dueAt: now.addingTimeInterval(4.9 * 3600),
            title: "", pageCount: 2,
            postmarkCity: "Lisbon", postmarkDate: "02·08", postmarkTime: "06:20"
        )

        // 3) In flight — yours to Ivan, Belgrade, further out.
        let ivanHours = FlightMath.flightHours(forKm: 2690)
        let toIvan = StoredLetter(
            direction: .outgoing, state: .inFlight,
            correspondentName: "Ivan", correspondentCity: "Belgrade", correspondentCountry: "Serbia",
            coordinate: belgrade, distanceKm: 2690, totalHours: ivanHours,
            releasedAt: now.addingTimeInterval(-0.17 * ivanHours * 3600),
            dueAt: now.addingTimeInterval(0.83 * ivanHours * 3600),
            title: "", pageCount: 1,
            postmarkCity: "Lisbon", postmarkDate: "04·08", postmarkTime: "11:02"
        )

        // 4) Grounded — Sofia's letter, held over the Pyrenees.
        let sofiaHours = FlightMath.flightHours(forKm: 2713)
        let fromSofia = StoredLetter(
            direction: .incoming, state: .grounded,
            correspondentName: "Sofia", correspondentCity: "Kraków", correspondentCountry: "Poland",
            coordinate: krakow, distanceKm: 2713, totalHours: sofiaHours,
            releasedAt: now.addingTimeInterval(-0.5 * sofiaHours * 3600),
            dueAt: now.addingTimeInterval(0.5 * sofiaHours * 3600),
            heldReason: "Grounded over the Pyrenees since 04:10",
            title: "", pageCount: 1,
            postmarkCity: "Kraków", postmarkDate: "31·07", postmarkTime: "18:40"
        )

        // 5) Kept — Mara has a shelf (multi-letter → opens Sender).
        let maraKept: [(String, String, String, String)] = [
            ("The market by the canal", "You were right about the peaches. I went back on Thursday…", "02·08", "2 AUG"),
            ("Rain, and your book again", "It rained all week and I read your book twice, slower the second time…", "19·07", "19 JUL"),
            ("The window seat", "I have found a café that would suit you exactly, which is why I refuse to go in…", "28·06", "28 JUN"),
            ("Before the summer scatters us", "There is a second thing, and it needed its own page…", "05·06", "5 JUN"),
        ]
        var kept: [StoredLetter] = maraKept.map { t in
            StoredLetter(
                direction: .incoming, state: .kept,
                correspondentName: "Mara Lindqvist", correspondentCity: "Paris", correspondentCountry: "France",
                coordinate: paris, distanceKm: 1452, totalHours: 9,
                title: t.0, pages: [t.1], pageCount: 1,
                postmarkCity: "Paris", postmarkDate: t.2, postmarkTime: "09:14",
                keptAt: now
            )
        }

        // Sofia — a single kept letter (opens the letter directly).
        kept.append(StoredLetter(
            direction: .incoming, state: .kept,
            correspondentName: "Sofia", correspondentCity: "Kraków", correspondentCountry: "Poland",
            coordinate: krakow, distanceKm: 2713, totalHours: sofiaHours,
            title: "Six days this time",
            pages: ["Six days this time — the storm over the Pyrenees kept the bird a while, and I am glad it waited rather than hurried."],
            pageCount: 1,
            postmarkCity: "Kraków", postmarkDate: "14·07", postmarkTime: "18:40",
            keptAt: now.addingTimeInterval(-86400)
        ))

        for l in [landed, toMara, toIvan, fromSofia] + kept { context.insert(l) }
        try? context.save()
    }

    // Canonical letter body from the prototype.
    static let page1 = """
    You were right about the peaches. I went back on Thursday and the woman in the blue apron remembered you — or pretended to, which is very nearly the same kindness.

    I have been writing this letter for four days in my head and eleven minutes on paper, which tells you something about me you already knew.

    It rained all week. I read your book twice, slower the second time, and I am sending it back with a receipt tucked at page 84 so you know exactly where I stopped to think of you.
    """

    static let page2 = """
    There is a second thing, and it needed its own page. In September the studio is sending me south for six weeks, and the train passes through your city on the ninth.

    I am not asking for anything. I am telling you where I will be, on which day, and at what hour, and leaving the rest to the post.

    If a letter of yours is in the air when I go, it will land in an empty flat and wait for me, which I find I do not mind at all.

    Write back badly and quickly. — M.
    """
}
