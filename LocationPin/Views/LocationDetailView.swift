import SwiftUI
import SwiftData
import MapKit

/// Szczegóły wpisu z możliwością edycji notatki/emotki oraz nawigacji.
struct LocationDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(LocationManager.self) private var locationManager
    @Environment(\.dismiss) private var dismiss

    @Bindable var location: SavedLocation

    @State private var showingDeleteConfirm = false

    var body: some View {
        Form {
            Section {
                Map(initialPosition: .region(
                    MKCoordinateRegion(
                        center: location.coordinate,
                        span: MKCoordinateSpan(latitudeDelta: 0.005, longitudeDelta: 0.005)
                    )
                )) {
                    Annotation("", coordinate: location.coordinate) {
                        Text(location.emoji)
                            .font(.system(size: 28))
                            .padding(6)
                            .background(Circle().fill(.white).shadow(radius: 2))
                    }
                }
                .frame(height: 200)
                .listRowInsets(EdgeInsets())
            }

            Section("Notatka") {
                TextField("Notatka", text: $location.note, axis: .vertical)
                    .lineLimit(1...4)
            }

            Section("Oznaczenie") {
                EmojiPickerView(selection: $location.emoji)
            }

            if let address = location.address, !address.isEmpty {
                Section("Adres") {
                    Text(address)
                }
            }

            if let photoData = location.photoData, let uiImage = UIImage(data: photoData) {
                Section("Zdjęcie") {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 250)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }

            Section {
                Text("Zapisano: \(location.createdAt.formatted(date: .long, time: .shortened))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section {
                Button {
                    openInMaps()
                } label: {
                    Label("Nawiguj", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                }

                Button(role: .destructive) {
                    showingDeleteConfirm = true
                } label: {
                    Label("Usuń lokalizację", systemImage: "trash")
                }
            }
        }
        .navigationTitle("Szczegóły")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            "Usunąć tę lokalizację?",
            isPresented: $showingDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Usuń", role: .destructive) {
                modelContext.delete(location)
                dismiss()
            }
            Button("Anuluj", role: .cancel) {}
        }
    }

    private func openInMaps() {
        let placemark = MKPlacemark(coordinate: location.coordinate)
        let mapItem = MKMapItem(placemark: placemark)
        mapItem.name = location.note.isEmpty ? "Zapisane miejsce" : location.note
        mapItem.openInMaps(launchOptions: [
            MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving
        ])
    }
}

#Preview {
    NavigationStack {
        LocationDetailView(
            location: SavedLocation(
                latitude: 52.2297,
                longitude: 21.0122,
                note: "Parking, piętro 3",
                emoji: "🚗",
                address: "Marszałkowska 1, Warszawa"
            )
        )
    }
    .environment(LocationManager())
    .modelContainer(for: SavedLocation.self, inMemory: true)
}
