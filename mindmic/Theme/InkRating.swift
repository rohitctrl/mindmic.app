import SwiftUI

/// A score from 0 to 10 as five dots. A partly earned dot is a smaller dot.
struct InkRating: View {
    let score: Double
    var size: CGFloat = 8

    /// How much of each dot is filled, by area.
    static func fills(for score: Double) -> [Double] {
        (0..<5).map { index in
            let share = min(1, max(0, score / 2 - Double(index)))
            return share >= 0.97 ? 1 : share <= 0.03 ? 0 : share
        }
    }

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(Self.fills(for: score).enumerated()), id: \.offset) { _, fill in
                Circle()
                    .fill(Ink.track)
                    .overlay {
                        Circle().fill(Ink.hot).scaleEffect(fill.squareRoot())
                    }
                    .frame(width: size, height: size)
            }
        }
        .accessibilityHidden(true)
    }
}
