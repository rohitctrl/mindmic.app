import SwiftUI

/// The end of what was said so far, in a strip next to the recorder.
struct LiveTextView: View {
    static let width: CGFloat = 380
    let text: String

    var body: some View {
        Text(LiveTranscript.tail(of: text, length: 150))
            .ink(14, .medium, line: 19)
            .foregroundStyle(RecorderInk.text)
            .lineLimit(4)
            .multilineTextAlignment(.leading)
            .frame(width: Self.width - 28, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(RecorderInk.ground)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("What Mindmic heard so far")
            .accessibilityValue(text)
    }
}

/// Goes behind the recorder and opens the strip while there are words. A menu of the recorder takes its place.
struct LiveTextAnchor: View {
    @ObservedObject var live: LiveTranscriber
    let isCovered: Bool

    var body: some View {
        Color.clear.recorderMenu("Live text", isPresented: !live.text.isEmpty && !isCovered) {
            LiveTextView(text: live.text)
        }
    }
}
