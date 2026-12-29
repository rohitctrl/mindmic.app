import SwiftUI

struct EmojiPickerView: View {
    @StateObject private var emojiManager = EmojiManager.shared
    @Binding var selectedEmoji: String
    @Binding var isPresented: Bool
    @State private var newEmojiText: String = ""
    @State private var isAddingCustomEmoji: Bool = false
    @State private var inputFeedbackMessage: String = ""
    private let columns: [GridItem] = [GridItem(.adaptive(minimum: 44), spacing: 10)]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(emojiManager.allEmojis, id: \.self) { emoji in
                        EmojiButton(
                            emoji: emoji,
                            isSelected: selectedEmoji == emoji,
                            isCustom: emojiManager.isCustomEmoji(emoji),
                            removeAction: {
                                attemptToRemoveCustomEmoji(emoji)
                            }
                        ) {
                            selectedEmoji = emoji
                            inputFeedbackMessage = ""
                            isPresented = false
                        }
                    }

                    AddEmojiButton {
                        isAddingCustomEmoji.toggle()
                        newEmojiText = ""
                        inputFeedbackMessage = ""
                    }
                }
            }
            .inkScroll()
            .frame(height: 260)

            if isAddingCustomEmoji {
                HStack(spacing: 8) {
                    InkField("➕", text: $newEmojiText, startsFocused: true, width: 60, onSubmit: attemptAddCustomEmoji)
                        .onChange(of: newEmojiText) { _, newValue in
                            let cleaned = newValue.firstValidEmojiCharacter()
                            if newEmojiText != cleaned {
                                newEmojiText = cleaned
                            }
                            inputFeedbackMessage = emojiManager.allEmojis.contains(newEmojiText) ? "Emoji already exists!" : ""
                        }
                    InkButton("Add", height: 40, action: attemptAddCustomEmoji)
                        .disabled(!newEmojiText.isValidEmoji || emojiManager.allEmojis.contains(newEmojiText))
                    InkButton("Cancel", kind: .outlined, height: 40) {
                        isAddingCustomEmoji = false
                        newEmojiText = ""
                        inputFeedbackMessage = ""
                    }
                }
                Text("Tip: Use ⌃⌘Space for emoji picker.").inkNote()
            }
            if !inputFeedbackMessage.isEmpty {
                HStack(alignment: .top, spacing: 8) {
                    InkSymbol(.warning, size: 16)
                    Text(inputFeedbackMessage)
                        .ink(14, .semibold, line: 18)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(18)
        .frame(width: 300)
        .foregroundStyle(Ink.ink)
        .background(Ink.paper.scaleEffect(1.5))
    }

    private func attemptAddCustomEmoji() {
        let trimmedEmoji = newEmojiText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedEmoji.isEmpty else {
            inputFeedbackMessage = "Emoji cannot be empty."
            return
        }
        guard trimmedEmoji.isValidEmoji else {
            inputFeedbackMessage = "Invalid emoji character."
            return
        }
        guard !emojiManager.allEmojis.contains(trimmedEmoji) else {
            inputFeedbackMessage = "Emoji already exists!"
            return
        }

        if emojiManager.addCustomEmoji(trimmedEmoji) {
            selectedEmoji = trimmedEmoji
            inputFeedbackMessage = ""
            isAddingCustomEmoji = false
            newEmojiText = ""
        } else {
            inputFeedbackMessage = "Could not add emoji."
        }
    }

    private func attemptToRemoveCustomEmoji(_ emojiToRemove: String) {
        guard emojiManager.isCustomEmoji(emojiToRemove) else { return }

        if PowerModeManager.shared.isEmojiInUse(emojiToRemove) {
            inputFeedbackMessage = "The emoji \"\(emojiToRemove)\" is currently used by one or more Power Modes and cannot be removed."
        } else {
            _ = emojiManager.removeCustomEmoji(emojiToRemove)
            inputFeedbackMessage = ""
        }
    }
}

private struct EmojiButton: View {
    let emoji: String
    let isSelected: Bool
    let isCustom: Bool
    let removeAction: () -> Void
    let selectAction: () -> Void

    var body: some View {
        Button(action: selectAction) {
            Text(emoji)
                .font(.system(size: 24))
                .frame(width: 44, height: 44)
                .background(isSelected ? Ink.pink : .clear)
                .overlay { Rectangle().strokeBorder(isSelected ? Ink.ink : Ink.line, lineWidth: isSelected ? 2 : 1) }
        }
        .buttonStyle(InkBareStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .overlay(alignment: .topTrailing) {
            if isCustom { InkCornerCross(name: "Remove \(emoji)", size: 16, action: removeAction) }
        }
    }
}

private struct AddEmojiButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            InkSymbol(.plus, size: 20)
                .frame(width: 44, height: 44)
                .overlay { Rectangle().inset(by: 1).stroke(Ink.ink, style: StrokeStyle(lineWidth: 2, dash: [5, 4])) }
        }
        .buttonStyle(InkBareStyle())
        .accessibilityLabel("Add Emoji")
        .help("Add custom emoji")
    }
}

extension String {
    var isValidEmoji: Bool {
        guard !self.isEmpty else { return false }
        return self.count == 1 && self.unicodeScalars.first?.properties.isEmoji ?? false
    }

    func firstValidEmojiCharacter() -> String {
        return self.filter { $0.unicodeScalars.allSatisfy { $0.properties.isEmoji } }.prefix(1).map(String.init).joined()
    }
}

#if DEBUG
struct EmojiPickerView_Previews: PreviewProvider {
    static var previews: some View {
        EmojiPickerView(
            selectedEmoji: .constant("😀"),
            isPresented: .constant(true)
        )
        .environmentObject(EmojiManager.shared)
    }
}
#endif

 