import SwiftUI
import SwiftData
import PhotosUI
import CoreLocation

/// Formularz tworzenia nowego wpisu.
/// Gdy `presetCoordinate` jest podane (np. z długiego przytrzymania na mapie),
/// używa tej współrzędnej zamiast bieżącej lokalizacji urządzenia.
/// Współrzędne są obsługiwane wyłącznie wewnętrznie — użytkownik ich nie widzi.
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

    @State private var showingCamera = false
    @State private var locationFailed = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Oznaczenie") {
                    EmojiPickerView(selection: $emoji)
                }

                Section("Notatka") {
                    TextField("Np. piętro 3, miejsce 14", text: $note, axis: .vertical)
                        .lineLimit(1...3)
                }

                Section("Zdjęcie") {
                    if let photoData, let uiImage = UIImage(data: photoData) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 200)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }

                    HStack(spacing: 12) {
                        PhotosPicker(
                            selection: $photoItem,
                            matching: .images,
                            photoLibrary: .shared()
                        ) {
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
                } else {
                    await locate()
                }
            }
            .onChange(of: photoItem) { _, newItem in
                Task {
                    photoData = try? await newItem?.loadTransferable(type: Data.self)
                }
            }
            .sheet(isPresented: $showingCamera) {
                CameraPicker { data in
                    photoData = data
                    photoItem = nil
                }
                .ignoresSafeArea()
            }
            .alert("Nie udało się ustalić lokalizacji", isPresented: $locationFailed) {
                Button("Ponów") { Task { await locate() } }
                Button("Anuluj", role: .cancel) { dismiss() }
            } message: {
                Text("Sprawdź, czy aplikacja ma dostęp do lokalizacji.")
            }
        }
    }

    private func locate() async {
        do {
            let location = try await locationManager.currentLocation()
            coordinate = location.coordinate
        } catch {
            locationFailed = true
        }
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
