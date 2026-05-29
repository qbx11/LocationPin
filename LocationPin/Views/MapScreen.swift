import SwiftUI
import SwiftData
import MapKit
import CoreLocation

/// Żądanie utworzenia nowego wpisu. `coordinate == nil` oznacza użycie
/// bieżącej lokalizacji; podana współrzędna pochodzi z przytrzymania na mapie.
private struct NewLocationRequest: Identifiable {
    let id = UUID()
    let coordinate: CLLocationCoordinate2D?
}

/// Rodzaj mapy wybierany przez użytkownika.
private enum MapKind: String, CaseIterable, Identifiable {
    case standard, satellite
    var id: Self { self }

    var title: String {
        switch self {
        case .standard: "Standardowa"
        case .satellite: "Satelita"
        }
    }

    var icon: String {
        switch self {
        case .standard: "map"
        case .satellite: "globe.americas.fill"
        }
    }

    var style: MapStyle {
        switch self {
        case .standard: .standard
        case .satellite: .imagery
        }
    }
}

struct MapScreen: View {
    @Environment(LocationManager.self) private var locationManager
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SavedLocation.createdAt, order: .reverse) private var locations: [SavedLocation]

    @State private var cameraPosition: MapCameraPosition = .userLocation(
        fallback: .automatic
    )
    @State private var newLocationRequest: NewLocationRequest?
    @State private var selectedLocation: SavedLocation?
    /// Zmiana wartości wyzwala haptyczny feedback przy zrzuceniu pinezki.
    @State private var dropHaptic = 0
    /// Zapobiega wielokrotnemu zrzuceniu pinezki w jednym cyklu gestu.
    @State private var didDrop = false
    /// True w trakcie gestu dwoma palcami (zoom/obrót) — blokuje zrzut pinezki.
    @State private var isMultiTouch = false
    /// Odliczanie przytrzymania; anulowane, gdy palec ruszy, podniesie się lub dojdzie drugi palec.
    @State private var holdTask: Task<Void, Never>?
    /// Wybrany rodzaj mapy (standardowa / satelita / hybrydowa).
    @State private var mapKind: MapKind = .standard

    var body: some View {
        NavigationStack {
            MapReader { proxy in
                Map(position: $cameraPosition) {
                    UserAnnotation()

                    ForEach(locations) { location in
                        Annotation(
                            location.note.isEmpty ? " " : location.note,
                            coordinate: location.coordinate
                        ) {
                            Button {
                                selectedLocation = location
                            } label: {
                                Text(location.emoji)
                                    .font(.system(size: 28))
                                    .padding(6)
                                    .background(Circle().fill(.white).shadow(radius: 2))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // Tymczasowa pinezka w miejscu przytrzymania (póki otwarty formularz).
                    if let pending = newLocationRequest?.coordinate {
                        Annotation("Nowa lokalizacja", coordinate: pending) {
                            Image(systemName: "mappin.circle.fill")
                                .font(.system(size: 34))
                                .foregroundStyle(.red)
                                .shadow(radius: 2)
                        }
                    }
                }
                .mapStyle(mapKind.style)
                .mapControls {
                    MapCompass()
                }
                // Przytrzymanie palca na mapie → zrzut pinezki w wybranym punkcie.
                // simultaneousGesture: mapa zachowuje własne przesuwanie/zoom,
                // a nasz gest działa równolegle (nie przejmuje dotyku na wyłączność).
                .simultaneousGesture(holdToAdd(proxy: proxy))
                // Wykrycie zoomu/obrotu (dwa palce) — anuluje odliczanie pinezki.
                .simultaneousGesture(multiTouchGuard())
                // Przyciski w prawym dolnym rogu (stos): u góry „Dodaj pinezkę
                // w mojej lokalizacji", pod nim „Pokaż moją lokalizację".
                // Dolny róg, aby nie zasłaniać kompasu (prawy górny róg).
                .overlay(alignment: .bottomTrailing) {
                    VStack(spacing: 12) {
                        Button {
                            newLocationRequest = NewLocationRequest(coordinate: nil)
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(.tint)
                                .frame(width: 44, height: 44)
                                .background(.regularMaterial, in: Circle())
                                .shadow(radius: 2)
                        }
                        .accessibilityLabel("Dodaj pinezkę w mojej lokalizacji")

                        Button {
                            Task { await centerOnUser() }
                        } label: {
                            Image(systemName: "location.fill")
                                .font(.system(size: 18, weight: .medium))
                                .foregroundStyle(.tint)
                                .frame(width: 44, height: 44)
                                .background(.regularMaterial, in: Circle())
                                .shadow(radius: 2)
                        }
                        .accessibilityLabel("Pokaż moją lokalizację")
                    }
                    .padding(.trailing, 10)
                    .padding(.bottom, 10)
                }
                // Wybór rodzaju mapy (lewy dolny róg) — z dala od kompasu i prawych przycisków.
                .overlay(alignment: .bottomLeading) {
                    Menu {
                        Picker("Rodzaj mapy", selection: $mapKind) {
                            ForEach(MapKind.allCases) { kind in
                                Label(kind.title, systemImage: kind.icon).tag(kind)
                            }
                        }
                    } label: {
                        Image(systemName: "square.3.layers.3d")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(.tint)
                            .frame(width: 44, height: 44)
                            .background(.regularMaterial, in: Circle())
                            .shadow(radius: 2)
                    }
                    .padding(.leading, 10)
                    .padding(.bottom, 10)
                    .accessibilityLabel("Rodzaj mapy")
                }
            }
            .navigationTitle("Mapa")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $newLocationRequest) { request in
                AddLocationSheet(presetCoordinate: request.coordinate)
                    .presentationDetents(request.coordinate == nil ? [.large] : [.medium, .large])
            }
            .navigationDestination(item: $selectedLocation) { location in
                LocationDetailView(location: location)
            }
            .sensoryFeedback(.impact(weight: .medium), trigger: dropHaptic)
            .task {
                locationManager.requestAuthorization()
            }
        }
    }

    /// Pobiera bieżącą lokalizację i animuje kamerę tak, by wyśrodkować ją na użytkowniku.
    @MainActor
    private func centerOnUser() async {
        locationManager.requestAuthorization()
        do {
            let location = try await locationManager.currentLocation()
            withAnimation {
                cameraPosition = .region(
                    MKCoordinateRegion(
                        center: location.coordinate,
                        span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
                    )
                )
            }
        } catch {
            // Brak uprawnień lub nie udało się ustalić pozycji — pomijamy po cichu.
        }
    }

    /// Parametry dobrane tak, by odwzorować zachowanie Apple Maps / Google Maps,
    /// które używają UILongPressGestureRecognizer z domyślnymi wartościami:
    ///  - czas przytrzymania ~0.5 s (minimumPressDuration),
    ///  - tolerancja ruchu ~10 pt (allowableMovement) — drgnięcie palca jest OK,
    ///    większy ruch traktujemy jako przesuwanie mapy, nie zrzut pinezki.
    private let holdDuration = 0.5
    private let holdTolerance: CGFloat = 10

    /// Detekcja przytrzymania oparta na czasie — wierne odwzorowanie
    /// UILongPressGestureRecognizer z Apple/Google Maps. DragGesture o zerowym
    /// dystansie emituje zdarzenie już w chwili dotknięcia (bez ruchu), więc:
    ///  - od razu konwertujemy punkt dotyku na współrzędną (póki mapa jest nieruchoma),
    ///  - uruchamiamy timer na `holdDuration`; po jego upływie spada pinezka —
    ///    bez konieczności poruszania palcem.
    /// Ruch ponad `holdTolerance` = przesuwanie mapy → timer anulowany (brak pinezki).
    /// Krótki tap nie zdąży odpalić timera, więc nie zrzuca przypadkowo.
    private func holdToAdd(proxy: MapProxy) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { value in
                let moved = hypot(value.translation.width, value.translation.height)
                if moved >= holdTolerance {
                    holdTask?.cancel()
                    holdTask = nil
                    return
                }
                guard holdTask == nil, !didDrop, !isMultiTouch else { return }
                guard let coordinate = proxy.convert(value.startLocation, from: .local) else { return }
                holdTask = Task { @MainActor in
                    try? await Task.sleep(for: .seconds(holdDuration))
                    guard !Task.isCancelled, !isMultiTouch else { return }
                    holdTask = nil
                    didDrop = true
                    dropHaptic += 1
                    newLocationRequest = NewLocationRequest(coordinate: coordinate)
                }
            }
            .onEnded { _ in
                holdTask?.cancel()
                holdTask = nil
                didDrop = false
            }
    }

    /// Gest dwoma palcami (zoom/obrót). Ustawia flagę blokującą zrzut pinezki,
    /// dzięki czemu powiększanie/pomniejszanie mapy nie dodaje przypadkowego miejsca.
    private func multiTouchGuard() -> some Gesture {
        MagnifyGesture(minimumScaleDelta: 0)
            .simultaneously(with: RotateGesture(minimumAngleDelta: .zero))
            .onChanged { _ in
                isMultiTouch = true
                holdTask?.cancel()
                holdTask = nil
            }
            .onEnded { _ in
                isMultiTouch = false
            }
    }
}

#Preview {
    MapScreen()
        .environment(LocationManager())
        .modelContainer(for: SavedLocation.self, inMemory: true)
}
