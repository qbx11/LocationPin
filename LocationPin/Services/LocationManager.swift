import Foundation
import CoreLocation
import Observation

/// Obserwowalny wrapper na CLLocationManager.
/// Zarządza uprawnieniami, jednorazowym pobraniem bieżącej pozycji oraz reverse geocodingiem.
@Observable
final class LocationManager: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()

    /// Aktualny status autoryzacji dostępu do lokalizacji.
    var authorizationStatus: CLAuthorizationStatus
    /// Ostatnia znana lokalizacja użytkownika.
    var lastLocation: CLLocation?
    /// Komunikat błędu do pokazania w UI (np. brak uprawnień).
    var errorMessage: String?

    /// Kontynuacje oczekujące na jednorazowy odczyt pozycji.
    private var locationContinuations: [CheckedContinuation<CLLocation, Error>] = []

    enum LocationError: LocalizedError {
        case denied
        case unavailable

        var errorDescription: String? {
            switch self {
            case .denied: "Brak dostępu do lokalizacji. Włącz go w Ustawieniach."
            case .unavailable: "Nie udało się ustalić lokalizacji."
            }
        }
    }

    override init() {
        authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
    }

    /// Prosi o uprawnienia, jeśli jeszcze nie zostały określone.
    func requestAuthorization() {
        if authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
    }

    /// Jednorazowo pobiera bieżącą lokalizację urządzenia.
    func currentLocation() async throws -> CLLocation {
        switch authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            throw LocationError.denied
        default:
            break
        }

        return try await withCheckedThrowingContinuation { continuation in
            locationContinuations.append(continuation)
            manager.requestLocation()
        }
    }

    /// Zamienia współrzędne na czytelny adres. Zwraca nil, jeśli się nie powiedzie.
    func reverseGeocode(_ coordinate: CLLocationCoordinate2D) async -> String? {
        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        guard let placemark = try? await geocoder.reverseGeocodeLocation(location).first else {
            return nil
        }
        let street = [placemark.thoroughfare, placemark.subThoroughfare]
            .compactMap { $0 }
            .joined(separator: " ")
        let parts: [String?] = [street, placemark.locality, placemark.country]
        let address = parts
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
        return address.isEmpty ? nil : address
    }

    // MARK: - CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        if authorizationStatus == .denied || authorizationStatus == .restricted {
            errorMessage = LocationError.denied.errorDescription
        } else {
            errorMessage = nil
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        lastLocation = location
        let pending = locationContinuations
        locationContinuations.removeAll()
        for continuation in pending {
            continuation.resume(returning: location)
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        errorMessage = error.localizedDescription
        let pending = locationContinuations
        locationContinuations.removeAll()
        for continuation in pending {
            continuation.resume(throwing: LocationError.unavailable)
        }
    }
}
