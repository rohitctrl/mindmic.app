import SwiftUI
// Edit existing word replacement entry
struct EditReplacementSheet: View {
    @ObservedObject var manager: WordReplacementManager
    let originalKey: String

    let onClose: () -> Void

    @State private var originalWord: String
    @State private var replacementWord: String

    // MARK: – Initialiser
    init(manager: WordReplacementManager, originalKey: String, onClose: @escaping () -> Void) {
        self.manager = manager
        self.originalKey = originalKey
        self.onClose = onClose
        _originalWord = State(initialValue: originalKey)
        _replacementWord = State(initialValue: manager.replacements[originalKey] ?? "")
    }

    var body: some View {
        InkSheet("Edit Word Replacement", titleSize: 26, width: 580) {
            InkButton("Cancel", kind: .outlined, size: .medium, action: onClose)
            InkButton("Save", size: .medium, action: saveChanges)
                .disabled(originalWord.isEmpty || replacementWord.isEmpty)
                .keyboardShortcut(.defaultAction)
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                Text("Update the word or phrase that should be automatically replaced.")
                    .inkBody()
                    .padding(.bottom, 18)
                ReplacementFields(originalWord: $originalWord, replacementWord: $replacementWord)
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 24)
        }
    }

    // MARK: – Actions
    private func saveChanges() {
        let newOriginal = originalWord.trimmingCharacters(in: .whitespacesAndNewlines)
        let newReplacement = replacementWord
        // Ensure at least one non-empty token
        let tokens = newOriginal
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !tokens.isEmpty, !newReplacement.isEmpty else { return }

        manager.updateReplacement(oldOriginal: originalKey, newOriginal: newOriginal, newReplacement: newReplacement)
        onClose()
    }
}

// MARK: – Preview
#if DEBUG
struct EditReplacementSheet_Previews: PreviewProvider {
    static var previews: some View {
        EditReplacementSheet(manager: WordReplacementManager(), originalKey: "hello", onClose: {})
    }
}
#endif