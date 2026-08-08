import Foundation
import CoreLocation

/// Real weather along the flight path. The bird shelters when there is an actual
/// storm where it currently is — grounding is honest, not scripted. Uses the
/// keyless Open-Meteo API, so it needs no entitlement or account.
enum WeatherService {

    struct Storm { let reason: String; let coordinate: CLLocationCoordinate2D }

    private struct Response: Decodable {
        struct Current: Decodable { let weather_code: Int?; let precipitation: Double?; let wind_speed_10m: Double? }
        let current: Current?
    }

    /// If a storm sits where the letter currently is, returns why. The position
    /// is the great-circle point at the flight's live progress.
    static func stormOnRoute(for letter: StoredLetter, loft: CLLocationCoordinate2D) async -> Storm? {
        let (origin, dest) = endpoints(for: letter, loft: loft)
        let here = FlightMath.intermediate(from: origin, to: dest, fraction: letter.progress())
        guard let code = await weatherCode(at: here) else { return nil }
        guard isStorm(code) else { return nil }
        let place = await placeName(for: here)
        let time = shortTime()
        return Storm(reason: "Grounded \(place.map { "over \($0)" } ?? "on the route") since \(time)", coordinate: here)
    }

    /// True when a previously grounded letter can fly again (skies cleared).
    static func hasCleared(for letter: StoredLetter, loft: CLLocationCoordinate2D) async -> Bool {
        let (origin, dest) = endpoints(for: letter, loft: loft)
        let here = FlightMath.intermediate(from: origin, to: dest, fraction: letter.progress())
        guard let code = await weatherCode(at: here) else { return false }
        return !isStorm(code)
    }

    // MARK: internals
    private static func endpoints(for letter: StoredLetter, loft: CLLocationCoordinate2D) -> (CLLocationCoordinate2D, CLLocationCoordinate2D) {
        // Outgoing flies loft → correspondent; incoming flies correspondent → loft.
        letter.direction == .outgoing ? (loft, letter.coordinate) : (letter.coordinate, loft)
    }

    private static func weatherCode(at c: CLLocationCoordinate2D) async -> Int? {
        var comps = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        comps.queryItems = [
            .init(name: "latitude", value: String(format: "%.3f", c.latitude)),
            .init(name: "longitude", value: String(format: "%.3f", c.longitude)),
            .init(name: "current", value: "weather_code,precipitation,wind_speed_10m"),
        ]
        guard let url = comps.url else { return nil }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let decoded = try JSONDecoder().decode(Response.self, from: data)
            return decoded.current?.weather_code
        } catch {
            return nil
        }
    }

    /// WMO weather codes: 65+ heavy rain, 80–82 rain showers, 95–99 thunderstorm.
    private static func isStorm(_ code: Int) -> Bool {
        code >= 95 || (code >= 80 && code <= 82) || (code >= 63 && code <= 67)
    }

    private static func placeName(for c: CLLocationCoordinate2D) async -> String? {
        let loc = CLLocation(latitude: c.latitude, longitude: c.longitude)
        return try? await withCheckedThrowingContinuation { cont in
            CLGeocoder().reverseGeocodeLocation(loc) { placemarks, error in
                if let name = placemarks?.first?.locality ?? placemarks?.first?.administrativeArea ?? placemarks?.first?.country {
                    cont.resume(returning: name)
                } else {
                    cont.resume(throwing: error ?? CocoaError(.coderInvalidValue))
                }
            }
        }
    }

    private static func shortTime() -> String {
        let f = DateFormatter(); f.dateFormat = "HH:mm"; return f.string(from: Date())
    }
}
