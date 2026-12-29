import SwiftUI

/// The model the app starts with, and how far its download is.
struct OnboardingModelBox: View {
    let model: ParakeetModel
    let state: OnboardingState.Model
    let progress: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(model.displayName).ink(17, .bold, tracking: -0.01, line: 22)
            Text("\(model.size), \(model.language)").inkNote()

            HStack(alignment: .top, spacing: 28) {
                fact("Speed") { InkRating(score: model.speed * 10) }
                    .accessibilityValue(String(format: "%.1f of 10", model.speed * 10))
                fact("Accuracy") { InkRating(score: model.accuracy * 10) }
                    .accessibilityValue(String(format: "%.1f of 10", model.accuracy * 10))
                fact("RAM") { Text(String(format: "%.1f GB", model.ramUsage)).ink(14, .semibold) }
            }
            .padding(.top, 14)

            if state != .missing {
                if state != .failed {
                    InkProgressBar(value: state == .downloading ? progress : 1, height: 8)
                        .animation(.smooth, value: progress)
                        .padding(.top, 16)
                        .accessibilityHidden(true)
                }
                Text(note)
                    .ink(13, state == .failed ? .semibold : .regular, line: 18)
                    .monospacedDigit()
                    .foregroundStyle(state == .failed ? Ink.ink : Ink.soft)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, state == .failed ? 14 : 6)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .frame(maxWidth: 400, alignment: .leading)
        .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
    }

    private var note: String {
        switch state {
        case .missing: ""
        case .downloading: progress < 1 ? OnboardingState.progress(progress, of: model.size) : "Downloaded. Getting it ready, this can take a minute."
        case .failed: "The download didn't finish. Check your connection and free space, then retry."
        case .onDisk: "Downloaded"
        case .ready: "Ready on this Mac"
        }
    }

    private func fact(_ name: String, @ViewBuilder value: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name).ink(13, line: 18).inkSoft()
            value().frame(height: 20)
        }
        .accessibilityElement(children: .combine)
    }
}
