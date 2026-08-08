import Foundation
import CoreLocation

/// Distance is the clock. A letter's flight time is proportional to the real
/// great-circle distance between the sender's loft and the recipient's city.
enum FlightMath {

    /// Great-circle distance in kilometres (haversine).
    static func distanceKm(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D) -> Double {
        let r = 6371.0
        let dLat = (b.latitude - a.latitude) * .pi / 180
        let dLon = (b.longitude - a.longitude) * .pi / 180
        let lat1 = a.latitude * .pi / 180
        let lat2 = b.latitude * .pi / 180
        let h = sin(dLat / 2) * sin(dLat / 2)
              + sin(dLon / 2) * sin(dLon / 2) * cos(lat1) * cos(lat2)
        return 2 * r * asin(min(1, sqrt(h)))
    }

    /// A pigeon's honest cruising pace. ~160 km per "hour" of flight in the
    /// compressed model — tuned so Lisbon→Paris (1,452 km) lands at ~9 hrs.
    static let kmPerFlightHour: Double = 161.0

    static func flightHours(forKm km: Double) -> Double {
        max(0.2, km / kmPerFlightHour)
    }

    /// Great-circle intermediate point at fraction f (0 = origin, 1 = dest).
    /// Slerp along the sphere — the real position of the bird right now, used to
    /// look up weather where it actually is.
    static func intermediate(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D, fraction f: Double) -> CLLocationCoordinate2D {
        let lat1 = a.latitude * .pi / 180, lon1 = a.longitude * .pi / 180
        let lat2 = b.latitude * .pi / 180, lon2 = b.longitude * .pi / 180
        let d = 2 * asin(min(1, sqrt(
            pow(sin((lat1 - lat2) / 2), 2) + cos(lat1) * cos(lat2) * pow(sin((lon1 - lon2) / 2), 2))))
        if d == 0 { return a }
        let A = sin((1 - f) * d) / sin(d)
        let B = sin(f * d) / sin(d)
        let x = A * cos(lat1) * cos(lon1) + B * cos(lat2) * cos(lon2)
        let y = A * cos(lat1) * sin(lon1) + B * cos(lat2) * sin(lon2)
        let z = A * sin(lat1) + B * sin(lat2)
        let lat = atan2(z, sqrt(x * x + y * y))
        let lon = atan2(y, x)
        return CLLocationCoordinate2D(latitude: lat * 180 / .pi, longitude: lon * 180 / .pi)
    }

    /// Progress 0…1 as a function of wall-clock time between release and due.
    static func progress(releasedAt: Date?, dueAt: Date?, now: Date = Date()) -> Double {
        guard let releasedAt, let dueAt, dueAt > releasedAt else { return 0 }
        let total = dueAt.timeIntervalSince(releasedAt)
        let done = now.timeIntervalSince(releasedAt)
        return min(1, max(0, done / total))
    }

    /// ETA text. Two delivery models: compressed (hours/minutes) — the default —
    /// and true mail time (days). The ETA is always derived from this flight's
    /// own progress so the number and the marker agree.
    static func etaText(totalHours: Double, progress: Double, compressed: Bool) -> String {
        let remainingHours = totalHours * (1 - progress)
        if remainingHours <= 0.02 { return "landing now" }
        if compressed {
            if remainingHours < 1 {
                return "\(Int((remainingHours * 60).rounded())) min left"
            }
            return "\(trim(remainingHours)) hrs left"
        } else {
            let days = remainingHours / 24
            return "\(trim(days)) days left"
        }
    }

    /// Short flight duration label, e.g. "9 hrs" / "2.4 days".
    static func durationText(totalHours: Double, compressed: Bool) -> String {
        if compressed {
            if totalHours < 1 { return "\(Int((totalHours * 60).rounded())) min" }
            return "\(trim(totalHours)) hrs"
        }
        return "\(trim(totalHours / 24)) days"
    }

    /// Formats a distance (stored in km) in the user's preferred unit. Distances
    /// are always kept in km internally; only the display converts to miles.
    static func kmText(_ km: Double) -> String {
        if UserStore.shared.useMiles {
            let miles = km * 0.621371
            return Int(miles.rounded()).formatted(.number.grouping(.automatic)) + " mi"
        }
        let n = Int(km.rounded())
        return n.formatted(.number.grouping(.automatic)) + " km"
    }

    private static func trim(_ v: Double) -> String {
        let r = (v * 10).rounded() / 10
        if r == r.rounded() { return String(Int(r)) }
        return String(format: "%.1f", r)
    }
}
