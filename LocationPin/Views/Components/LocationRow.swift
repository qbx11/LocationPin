import SwiftUI

/// Pojedynczy wiersz listy lokalizacji: emotka, notatka, adres i data.
struct LocationRow: View {
    let location: SavedLocation

    var body: some View {
        HStack(spacing: 12) {
            Text(location.emoji)
                .font(.system(size: 32))
                .frame(width: 44, height: 44)
                .background(Circle().fill(Color(.secondarySystemBackground)))

            VStack(alignment: .leading, spacing: 2) {
                Text(location.note.isEmpty ? "Bez notatki" : location.note)
                    .font(.headline)
                    .foregroundStyle(location.note.isEmpty ? .secondary : .primary)
                    .lineLimit(1)

                if let address = location.address, !address.isEmpty {
                    Text(address)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Text(location.createdAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            Spacer()
        }
        .padding(.vertical, 4)
    }
}
