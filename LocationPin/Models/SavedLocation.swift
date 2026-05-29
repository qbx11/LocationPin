import Foundation
import SwiftData
import CoreLocation

/// Pojedyncza zapisana lokalizacja wraz z notatką, emotką i opcjonalnym zdjęciem.
/// SwiftData zarządza zapisem/odczytem tego modelu lokalnie na urządzeniu.
@Model
final class SavedLocation {
    var id: UUID
    var latitude: Double
    var longitude: Double
    var note: String
    var emoji: String
    /// Zdjęcie trzymane poza główną bazą, by nie obciążać store'a.
    @Attribute(.externalStorage) var photoData: Data?
    /// Adres uzyskany przez reverse geocoding (cache'owany po zapisie).
    var address: String?
    var createdAt: Date

    init(
        latitude: Double,
        longitude: Double,
        note: String = "",
        emoji: String = "📍",
        photoData: Data? = nil,
        address: String? = nil,
        createdAt: Date = .now
    ) {
        self.id = UUID()
        self.latitude = latitude
        self.longitude = longitude
        self.note = note
        self.emoji = emoji
        self.photoData = photoData
        self.address = address
        self.createdAt = createdAt
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}
