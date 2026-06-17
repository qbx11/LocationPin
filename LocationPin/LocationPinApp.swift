import SwiftUI
import SwiftData

@main
struct LocationPinApp: App {
    /// Współdzielony serwis lokalizacji.
    @State private var locationManager = LocationManager()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(locationManager)
        }
        .modelContainer(for: SavedLocation.self)
    }
}
