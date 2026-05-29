import SwiftUI
import SwiftData

struct LocationListScreen: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SavedLocation.createdAt, order: .reverse) private var locations: [SavedLocation]

    @State private var searchText = ""

    private var filteredLocations: [SavedLocation] {
        guard !searchText.isEmpty else { return locations }
        let query = searchText.lowercased()
        return locations.filter {
            $0.note.lowercased().contains(query) ||
            ($0.address?.lowercased().contains(query) ?? false)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if locations.isEmpty {
                    ContentUnavailableView(
                        "Brak zapisanych miejsc",
                        systemImage: "mappin.slash",
                        description: Text("Zapisz lokalizację na zakładce Mapa.")
                    )
                } else {
                    List {
                        ForEach(filteredLocations) { location in
                            NavigationLink {
                                LocationDetailView(location: location)
                            } label: {
                                LocationRow(location: location)
                            }
                        }
                        .onDelete(perform: delete)
                    }
                }
            }
            .navigationTitle("Lista")
            .searchable(text: $searchText, prompt: "Szukaj w notatkach i adresach")
        }
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(filteredLocations[index])
        }
    }
}

#Preview {
    LocationListScreen()
        .modelContainer(for: SavedLocation.self, inMemory: true)
}
