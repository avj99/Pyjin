import Foundation
import CoreLocation
import Observation

/// Reads the device's current location once and reverse-geocodes it to a city,
/// so the loft can be set to where you actually are.
@Observable
final class LocationManager: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()

    var authorization: CLAuthorizationStatus = .notDetermined
    var isResolving = false
    var resolvedCity: String?
    var resolvedCountry: String?
    var resolvedCoordinate: CLLocationCoordinate2D?
    var errorText: String?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        authorization = manager.authorizationStatus
    }

    /// Ask permission (if needed) and fetch one fix.
    func useCurrentLocation() {
        errorText = nil
        isResolving = true
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        default:
            isResolving = false
            errorText = "Location access is off. You can enter your loft by hand."
        }
    }

    func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        authorization = m.authorizationStatus
        if isResolving, m.authorizationStatus == .authorizedWhenInUse || m.authorizationStatus == .authorizedAlways {
            m.requestLocation()
        } else if isResolving, m.authorizationStatus == .denied || m.authorizationStatus == .restricted {
            isResolving = false
            errorText = "Location access is off. You can enter your loft by hand."
        }
    }

    func locationManager(_ m: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        resolvedCoordinate = loc.coordinate
        CLGeocoder().reverseGeocodeLocation(loc) { [weak self] placemarks, _ in
            guard let self else { return }
            self.isResolving = false
            if let p = placemarks?.first {
                self.resolvedCity = p.locality ?? p.administrativeArea ?? "Here"
                self.resolvedCountry = p.country ?? ""
            }
        }
    }

    func locationManager(_ m: CLLocationManager, didFailWithError error: Error) {
        isResolving = false
        errorText = "Couldn't read your location. Enter your loft by hand."
    }
}
