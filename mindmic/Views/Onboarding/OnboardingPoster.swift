import SwiftUI

/// The print of one step. It is printed when it appears: pink lands first, then green goes over it.
struct OnboardingPoster: View {
    let step: OnboardingStep
    /// The sign on the big key.
    var sign = ""
    /// How full the stack of ink is, from 0 to 1.
    var filled: CGFloat = 1
    var bars = VoiceBars.resting
    let size: CGSize

    @State private var progress: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Sheet(step: step, sign: sign, bars: bars, size: size, progress: reduceMotion ? 1 : progress, filled: filled)
            .animation(reduceMotion ? nil : .smooth(duration: 0.5), value: filled)
            .onAppear {
                withAnimation(.linear(duration: 0.8)) { progress = 1 }
            }
    }

    private struct Sheet: View, Animatable {
        let step: OnboardingStep
        let sign: String
        let bars: [CGFloat]
        let size: CGSize
        var progress: CGFloat
        var filled: CGFloat

        var animatableData: AnimatablePair<CGFloat, CGFloat> {
            get { AnimatablePair(progress, filled) }
            set { (progress, filled) = (newValue.first, newValue.second) }
        }

        var body: some View {
            InkPrintView(art: art.poster(in: size), designSize: InkArt.onboardingSize, press: InkPress(progress: progress))
        }

        private var art: InkArt {
            switch step {
            case .welcome: .mouth
            case .microphone: .ear
            case .accessibility: .cursor
            case .screen: .openEye
            case .shortcut: .key(sign: sign)
            case .model: .load(filled: filled)
            case .tryOut: .voice(bars)
            }
        }
    }
}

/// The last print. Its bars move with the voice while the app records.
struct VoicePoster: View {
    let recorder: Recorder
    let isRecording: Bool
    let size: CGSize
    @Binding var hasSpoken: Bool

    @State private var bars = VoiceBars()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        OnboardingPoster(step: .tryOut, bars: isRecording && !reduceMotion ? bars.heights : VoiceBars.resting, size: size)
            .task(id: isRecording) {
                guard isRecording else { return }
                bars = VoiceBars()
                hasSpoken = false
                while !Task.isCancelled {
                    let level = Double(recorder.audioMeter.averagePower)
                    bars.hear(level)
                    if VoiceBars.isVoice(level), !hasSpoken { hasSpoken = true }
                    try? await Task.sleep(for: .seconds(0.07))
                }
            }
    }
}
