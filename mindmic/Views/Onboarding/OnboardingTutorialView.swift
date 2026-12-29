import SwiftUI

/// What to do to try the app, with the next thing in bold.
struct OnboardingTryOutList: View {
    /// The line to do next, or none when all is done.
    let current: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            ForEach(Array(OnboardingTryOut.lines.enumerated()), id: \.offset) { index, line in
                HStack(spacing: 12) {
                    Text("\(index + 1)").monospacedDigit().frame(width: 16, alignment: .leading)
                    Text(line)
                }
                .ink(16, index == current ? .semibold : .regular, line: 22)
                .foregroundStyle(index == current ? Ink.ink : Ink.soft)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(index == current ? .isSelected : [])
            }
        }
    }
}

/// The shortcut that was chosen two steps before.
struct OnboardingShortcutChip: View {
    let hotkey: HotkeyManager.HotkeyOption

    var body: some View {
        let isCustom = hotkey == .custom
        let sign = isCustom ? OnboardingShortcutPanel.customShortcut : OnboardingKey.sign(for: hotkey.displayName)
        if hotkey != .none, !sign.isEmpty {
            HStack(spacing: 10) {
                Text(sign).font(InkFont.font(19, .medium))
                if !isCustom, hotkey != .fn { Text(OnboardingKey.name(for: hotkey.displayName)).font(InkFont.font(16, .semibold)) }
            }
            .lineLimit(1)
            .padding(.horizontal, 16)
            .frame(height: 46)
            .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Your shortcut: \(isCustom ? sign : OnboardingKey.name(for: hotkey.displayName))")
        }
    }
}

/// Where the first words land.
struct OnboardingTextArea: View {
    @Binding var text: String
    @Binding var isWriting: Bool
    @FocusState private var isFocused: Bool

    var body: some View {
        TextEditor(text: $text)
            .font(InkFont.font(27, .bold))
            .tracking(-0.54)
            .scrollContentBackground(.hidden)
            .focused($isFocused)
            .overlay(alignment: .topLeading) {
                if text.isEmpty {
                    Text("Click here and start speaking")
                        .ink(27, .bold, tracking: -0.02)
                        .foregroundStyle(Ink.placeholder)
                        // The text of an editor starts five points in.
                        .padding(.leading, 5)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 17)
            .padding(.vertical, 20)
            .frame(height: 190)
            .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
            .overlay { if isFocused { Rectangle().inset(by: 2).strokeBorder(Ink.hot, lineWidth: 2) } }
            .accessibilityLabel("Try it here")
            .onAppear { isFocused = true }
            .onChange(of: isFocused) { isWriting = isFocused }
    }
}
