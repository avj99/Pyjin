import Foundation
import SwiftData
import CoreLocation

enum LetterDirection: String, Codable { case incoming, outgoing }

/// The lifecycle of a letter. In-flight/grounded carry flight fields; landed/kept
/// carry read content. One entity spans both "flight" and "letter" concerns.
enum LetterState: String, Codable {
    case inFlight   // outgoing, or incoming and still aloft
    case grounded   // held by weather
    case landed     // arrived, not yet opened/kept
    case kept       // read and saved
}

@Model
final class StoredLetter {
    // Note: no `.unique` constraint — CloudKit-backed stores disallow it, and
    // every attribute carries a default value so the schema is CloudKit-valid.
    var id: UUID = UUID()
    var directionRaw: String = LetterDirection.incoming.rawValue
    var stateRaw: String = LetterState.kept.rawValue

    // Correspondent (recipient if outgoing, sender if incoming)
    var correspondentName: String = ""
    var correspondentCity: String = ""
    var correspondentCountry: String = ""
    var lat: Double = 0
    var lon: Double = 0
    var contactIdentifier: String?     // links to a CNContact when picked

    // Flight
    var distanceKm: Double = 0
    var totalHours: Double = 0
    var releasedAt: Date?
    var dueAt: Date?
    var heldReason: String?

    // Content
    var title: String = ""
    var pages: [String] = []           // one string per page of received prose
    var richBody: Data?                // RTF of a composed (outgoing) letter
    var pageCount: Int = 1
    var postmarkCity: String = ""
    var postmarkDate: String = ""      // "02·08"
    var postmarkTime: String = ""      // "09:14"
    var enclosure: Data?               // enclosed photograph (page 2)
    var enclosureCaption: String?
    var portrait: Data?                // correspondent portrait plate

    var createdAt: Date = Date()
    var keptAt: Date?

    init(direction: LetterDirection,
         state: LetterState,
         correspondentName: String,
         correspondentCity: String,
         correspondentCountry: String = "",
         coordinate: CLLocationCoordinate2D,
         contactIdentifier: String? = nil,
         distanceKm: Double,
         totalHours: Double,
         releasedAt: Date? = nil,
         dueAt: Date? = nil,
         heldReason: String? = nil,
         title: String = "",
         pages: [String] = [],
         richBody: Data? = nil,
         pageCount: Int = 1,
         postmarkCity: String = "",
         postmarkDate: String = "",
         postmarkTime: String = "",
         enclosure: Data? = nil,
         enclosureCaption: String? = nil,
         portrait: Data? = nil,
         createdAt: Date = Date(),
         keptAt: Date? = nil) {
        self.id = UUID()
        self.directionRaw = direction.rawValue
        self.stateRaw = state.rawValue
        self.correspondentName = correspondentName
        self.correspondentCity = correspondentCity
        self.correspondentCountry = correspondentCountry
        self.lat = coordinate.latitude
        self.lon = coordinate.longitude
        self.contactIdentifier = contactIdentifier
        self.distanceKm = distanceKm
        self.totalHours = totalHours
        self.releasedAt = releasedAt
        self.dueAt = dueAt
        self.heldReason = heldReason
        self.title = title
        self.pages = pages
        self.richBody = richBody
        self.pageCount = pageCount
        self.postmarkCity = postmarkCity
        self.postmarkDate = postmarkDate
        self.postmarkTime = postmarkTime
        self.enclosure = enclosure
        self.enclosureCaption = enclosureCaption
        self.portrait = portrait
        self.createdAt = createdAt
        self.keptAt = keptAt
    }
}

// MARK: Derived, non-persisted helpers
extension StoredLetter {
    var direction: LetterDirection { LetterDirection(rawValue: directionRaw) ?? .incoming }
    var state: LetterState {
        get { LetterState(rawValue: stateRaw) ?? .kept }
        set { stateRaw = newValue.rawValue }
    }
    var coordinate: CLLocationCoordinate2D { .init(latitude: lat, longitude: lon) }
    var isHeld: Bool { state == .grounded }
    var isInFlight: Bool { state == .inFlight || state == .grounded }

    /// Live progress from the wall clock; grounded flights freeze.
    func progress(now: Date = Date()) -> Double {
        if state == .grounded {
            // Freeze at whatever fraction was reached when grounded.
            return min(0.62, FlightMath.progress(releasedAt: releasedAt, dueAt: dueAt, now: now))
        }
        if state == .landed || state == .kept { return 1 }
        return FlightMath.progress(releasedAt: releasedAt, dueAt: dueAt, now: now)
    }

    func etaText(compressed: Bool, now: Date = Date()) -> String {
        FlightMath.etaText(totalHours: totalHours, progress: progress(now: now), compressed: compressed)
    }

    var routeLine: String {
        "\(UserStore.loftCityShort) → \(correspondentCity) · \(FlightMath.kmText(distanceKm))"
    }
}
