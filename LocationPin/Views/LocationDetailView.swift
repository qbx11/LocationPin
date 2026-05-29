import SwiftUI
import SwiftData
import MapKit
import PhotosUI

/// Szczegóły wpisu. Domyślnie tryb podglądu (od góry: Nawiguj, notatka, adres,
/// duże zdjęcie). Edycja danych jest możliwa dopiero po wciśnięciu „Edytuj".
struct LocationDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Bindable var location: SavedLocation

    @State private var isEditing = false
    @State private var showingDeleteConfirm = false
    @State private var showingCamera = false
    @State private var photoItem: PhotosPickerItem?

    var body: some View {
        Form {
            if isEditing {
                editingContent
            } else {
                viewingContent
            }
        }
        .navigationTitle("Szczegóły")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(isEditing ? "Gotowe" : "Edytuj") {
                    isEditing.toggle()
                }
                .fontWeight(isEditing ? .semibold : .regular)
            }
        }
        .onChange(of: photoItem) { _, newItem in
            Task {
                if let data = try? await newItem?.loadTransferable(type: Data.self) {
                    location.photoData = data
                }
            }
        }
        .sheet(isPresented: $showingCamera) {
            CameraPicker { data in
                location.photoData = data
                photoItem = nil
            }
            .ignoresSafeArea()
        }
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

    // MARK: - Tryb podglądu

    @ViewBuilder
    private var viewingContent: some View {
        Section {
            Button {
                openInMaps()
            } label: {
                Label("Nawiguj", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
            }
        }

        Section("Notatka") {
            HStack(spacing: 10) {
                Text(location.emoji)
                    .font(.title2)
                Text(location.note.isEmpty ? "Bez notatki" : location.note)
                    .foregroundStyle(location.note.isEmpty ? .secondary : .primary)
            }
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
                    .frame(maxWidth: .infinity)
                    .frame(maxHeight: 420)
                    .listRowInsets(EdgeInsets())
            }
        }
    }

    // MARK: - Tryb edycji

    @ViewBuilder
    private var editingContent: some View {
        Section("Oznaczenie") {
            EmojiPickerView(selection: $location.emoji)
        }

        Section("Notatka") {
            TextField("Notatka", text: $location.note, axis: .vertical)
                .lineLimit(1...4)
        }

        Section("Zdjęcie") {
            if let photoData = location.photoData, let uiImage = UIImage(data: photoData) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 200)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            HStack(spacing: 12) {
                PhotosPicker(selection: $photoItem, matching: .images, photoLibrary: .shared()) {
                    Label("Dodaj zdjęcie", systemImage: "photo.on.rectangle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button {
                    showingCamera = true
                } label: {
                    Label("Zrób zdjęcie", systemImage: "camera")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(!CameraPicker.isAvailable)
            }

            if location.photoData != nil {
                Button("Usuń zdjęcie", role: .destructive) {
                    location.photoData = nil
                    photoItem = nil
                }
            }
        }

        Section {
            Button(role: .destructive) {
                showingDeleteConfirm = true
            } label: {
                Label("Usuń lokalizację", systemImage: "trash")
            }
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
