import SwiftUI

struct RootTabView: View {
    var body: some View {
        TabView {
            MapScreen()
                .tabItem {
                    Label("Mapa", systemImage: "map")
                }

            LocationListScreen()
                .tabItem {
                    Label("Lista", systemImage: "list.bullet")
                }
        }
    }
}

#Preview {
    RootTabView()
        .environment(LocationManager())
        .modelContainer(for: SavedLocation.self, inMemory: true)
}
