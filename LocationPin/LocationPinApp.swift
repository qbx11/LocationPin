import SwiftUI
import SwiftData

@main
struct LocationPinApp: App {
    /// Serwis lokalizacji współdzielony przez cały interfejs.
    @State private var locationManager = LocationManager()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(locationManager)
        }
        .modelContainer(for: SavedLocation.self)
    }
}
