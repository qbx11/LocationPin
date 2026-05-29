import SwiftUI
import SwiftData
import PhotosUI
import CoreLocation

/// Formularz tworzenia nowego wpisu.
/// Gdy `presetCoordinate` jest podane (np. z długiego przytrzymania na mapie),
/// używa tej współrzędnej zamiast bieżącej lokalizacji urządzenia.
struct AddLocationSheet: View {
    @Environment(LocationManager.self) private var locationManager
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    /// Gotowa współrzędna wybrana na mapie; nil = użyj bieżącej lokalizacji.
    var presetCoordinate: CLLocationCoordinate2D? = nil

    @State private var note = ""
    @State private var emoji = "📍"
    @State private var coordinate: CLLocationCoordinate2D?
    @State private var photoItem: PhotosPickerItem?
    @State private var photoData: Data?

    @State private var isLocating = true
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section(presetCoordinate == nil ? "Bieżąca lokalizacja" : "Wybrane miejsce na mapie") {
                    if isLocating {
                        HStack {
                            ProgressView()
                            Text("Ustalanie pozycji…")
                                .foregroundStyle(.secondary)
                        }
                    } else if let coordinate {
                        Label(
                            String(format: "%.5f, %.5f", coordinate.latitude, coordinate.longitude),
                            systemImage: presetCoordinate == nil ? "location.fill" : "mappin.circle.fill"
                        )
                        .font(.subheadline)
                    } else {
                        Label(errorMessage ?? "Brak lokalizacji", systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.red)
                        Button("Spróbuj ponownie") { Task { await locate() } }
                    }
                }

                Section("Notatka") {
                    TextField("Np. piętro 3, miejsce 14", text: $note, axis: .vertical)
                        .lineLimit(1...3)
                }

                Section("Oznaczenie") {
                    EmojiPickerView(selection: $emoji)
                }

                Section("Zdjęcie") {
                    if let photoData, let uiImage = UIImage(data: photoData) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 200)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    PhotosPicker(
                        selection: $photoItem,
                        matching: .images,
                        photoLibrary: .shared()
                    ) {
                        Label(
                            photoData == nil ? "Dodaj zdjęcie" : "Zmień zdjęcie",
                            systemImage: "photo"
                        )
                    }
                    if photoData != nil {
                        Button("Usuń zdjęcie", role: .destructive) {
                            photoData = nil
                            photoItem = nil
                        }
                    }
                }
            }
            .navigationTitle("Nowa lokalizacja")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Anuluj") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Zapisz") { save() }
                        .disabled(coordinate == nil)
                }
            }
            .task {
                if let presetCoordinate {
                    coordinate = presetCoordinate
                    isLocating = false
                } else {
                    await locate()
                }
            }
            .onChange(of: photoItem) { _, newItem in
                Task {
                    photoData = try? await newItem?.loadTransferable(type: Data.self)
                }
            }
        }
    }

    private func locate() async {
        isLocating = true
        errorMessage = nil
        do {
            let location = try await locationManager.currentLocation()
            coordinate = location.coordinate
        } catch {
            errorMessage = error.localizedDescription
        }
        isLocating = false
    }

    private func save() {
        guard let coordinate else { return }
        let location = SavedLocation(
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            emoji: emoji,
            photoData: photoData
        )
        modelContext.insert(location)

        // Reverse geocoding w tle — uzupełnia adres po zapisaniu wpisu.
        Task {
            if let address = await locationManager.reverseGeocode(coordinate) {
                location.address = address
            }
        }
        dismiss()
    }
}

#Preview {
    AddLocationSheet()
        .environment(LocationManager())
        .modelContainer(for: SavedLocation.self, inMemory: true)
}
