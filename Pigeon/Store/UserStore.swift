import Foundation
import Observation
import CoreLocation

/// The user's profile — their loft (home city), Apple identity, and delivery
/// preference. Persisted to UserDefaults; letters themselves live in SwiftData.
/// Nothing leaves the device.
@Observable
final class UserStore {
    static let shared = UserStore()

    private let d = UserDefaults.standard
    private enum K {
        static let onboarded = "pigeon.onboarded"
        static let appleUserID = "pigeon.appleUserID"
        static let displayName = "pigeon.displayName"
        static let loftCity = "pigeon.loftCity"
        static let loftCountry = "pigeon.loftCountry"
        static let loftLat = "pigeon.loftLat"
        static let loftLon = "pigeon.loftLon"
        static let compressed = "pigeon.compressed"
        static let notificationsAllowed = "pigeon.notifAllowed"
        static let useMiles = "pigeon.useMiles"
    }

    var isOnboarded: Bool { didSet { d.set(isOnboarded, forKey: K.onboarded) } }
    var appleUserID: String? { didSet { d.set(appleUserID, forKey: K.appleUserID) } }
    var displayName: String { didSet { d.set(displayName, forKey: K.displayName) } }
    var loftCity: String { didSet { d.set(loftCity, forKey: K.loftCity) } }
    var loftCountry: String { didSet { d.set(loftCountry, forKey: K.loftCountry) } }
    var loftLat: Double { didSet { d.set(loftLat, forKey: K.loftLat) } }
    var loftLon: Double { didSet { d.set(loftLon, forKey: K.loftLon) } }
    /// Compressed (hours) vs true mail time (days). Compressed is the default.
    var deliveryCompressed: Bool { didSet { d.set(deliveryCompressed, forKey: K.compressed) } }
    var notificationsAllowed: Bool { didSet { d.set(notificationsAllowed, forKey: K.notificationsAllowed) } }
    /// Show distances in miles instead of kilometres. Kilometres is the default.
    var useMiles: Bool { didSet { d.set(useMiles, forKey: K.useMiles) } }

    private init() {
        isOnboarded = d.bool(forKey: K.onboarded)
        appleUserID = d.string(forKey: K.appleUserID)
        displayName = d.string(forKey: K.displayName) ?? ""
        loftCity = d.string(forKey: K.loftCity) ?? "Lisbon"
        loftCountry = d.string(forKey: K.loftCountry) ?? "Portugal"
        loftLat = d.object(forKey: K.loftLat) as? Double ?? 38.7223
        loftLon = d.object(forKey: K.loftLon) as? Double ?? -9.1393
        deliveryCompressed = d.object(forKey: K.compressed) as? Bool ?? true
        notificationsAllowed = d.bool(forKey: K.notificationsAllowed)
        useMiles = d.bool(forKey: K.useMiles)   // defaults to false → kilometres
    }

    var loftCoordinate: CLLocationCoordinate2D { .init(latitude: loftLat, longitude: loftLon) }

    /// Just the city, no country — used in route labels ("Lisbon → Paris").
    static var loftCityShort: String { shared.loftCity }

    var loftLabel: String {
        loftCountry.isEmpty ? loftCity : "\(loftCity), \(loftCountry)"
    }

    func setLoft(city: String, country: String, coordinate: CLLocationCoordinate2D) {
        loftCity = city
        loftCountry = country
        loftLat = coordinate.latitude
        loftLon = coordinate.longitude
    }

    /// Wipe all profile data and return to a first-launch state. Used by
    /// "Delete account"; the caller separately clears the SwiftData letters.
    func resetAll() {
        for key in [K.onboarded, K.appleUserID, K.displayName, K.loftCity, K.loftCountry,
                    K.loftLat, K.loftLon, K.compressed, K.notificationsAllowed, K.useMiles] {
            d.removeObject(forKey: key)
        }
        appleUserID = nil
        displayName = ""
        loftCity = "Lisbon"
        loftCountry = "Portugal"
        loftLat = 38.7223
        loftLon = -9.1393
        deliveryCompressed = true
        notificationsAllowed = false
        useMiles = false
        isOnboarded = false          // set last so the UI flips to onboarding
    }
}
