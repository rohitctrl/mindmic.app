import SwiftUI

/// A view that provides a fallback UI to display transcribed text when it cannot be pasted automatically.
struct TranscriptionFallbackView: View {
    let transcriptionText: String
    let onCopy: () -> Void
    let onClose: () -> Void
    let onTextChange: ((String) -> Void)?

    @State private var editableText: String = ""

    /// How high one line of the text is, and everything around the text together. The window is made to fit from these.
    static let textSize: CGFloat = 14
    static let line: CGFloat = 20
    static let surroundings = CGSize(width: 2 * (border + textMargin), height: titleBar + border + 12 + 16)

    private static let border: CGFloat = 2
    private static let titleBar: CGFloat = 34
    private static let textMargin: CGFloat = 16

    var body: some View {
        VStack(spacing: 0) {
            // Title Bar
            Text("Mindmic")
                .ink(14, .heavy, tracking: -0.045, line: 18)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .trailing) {
                    Button {
                        ClipboardManager.copyToClipboard(editableText)
                        onCopy()
                    } label: {
                        InkSymbol(.copy, size: 12)
                    }
                    .buttonStyle(InkButtonStyle(size: .small, square: true, height: 22))
                    .accessibilityLabel("Copy")
                    .help("Copy")
                    .padding(.trailing, 6)
                }
                .padding(.top, Self.border)
                .frame(height: Self.titleBar - Self.border)
                .overlay(alignment: .bottom) { InkRule(Self.border).offset(y: Self.border) }
                .padding(.bottom, Self.border)

            // Text Editor
            TextEditor(text: $editableText)
                .font(InkFont.font(Self.textSize))
                .lineSpacing(Self.line - Self.textSize * InkFont.naturalLine)
                .scrollContentBackground(.hidden)
                // The editor itself already keeps five points free on both sides.
                .padding(.horizontal, Self.border + Self.textMargin - 5)
                .padding(.top, 12)
                .padding(.bottom, Self.border)
                .accessibilityLabel("Transcription")
                .onAppear {
                    editableText = transcriptionText
                }
                .onChange(of: editableText) { _, newValue in
                    onTextChange?(newValue)
                }
        }
        .foregroundStyle(Ink.ink)
        .background(Ink.paper)
        .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: Self.border) }
        .background(
            Button("", action: onClose)
                .keyboardShortcut("w", modifiers: .command)
                .hidden()
        )
    }
}
