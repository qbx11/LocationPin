import SwiftUI

/// Pozioma paleta szybkiego wyboru emotki oznaczającej lokalizację.
struct EmojiPickerView: View {
    @Binding var selection: String

    /// Najczęstsze emotki dla miejsc (auto, parking, dom itp.).
    private let emojis = ["📍", "🚗", "🅿️", "🏠", "🏢", "🍽️", "🛒", "⭐️", "🏥", "🏖️", "⛽️", "🚲"]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(emojis, id: \.self) { emoji in
                    Button {
                        selection = emoji
                    } label: {
                        Text(emoji)
                            .font(.system(size: 28))
                            .frame(width: 48, height: 48)
                            .background(
                                Circle()
                                    .fill(selection == emoji
                                          ? Color.accentColor.opacity(0.25)
                                          : Color(.secondarySystemBackground))
                            )
                            .overlay(
                                Circle()
                                    .stroke(Color.accentColor,
                                            lineWidth: selection == emoji ? 2 : 0)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 4)
        }
    }
}

#Preview {
    @Previewable @State var selection = "🚗"
    return EmojiPickerView(selection: $selection)
        .padding()
}
