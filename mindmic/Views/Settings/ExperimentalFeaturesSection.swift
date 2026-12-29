import SwiftUI

struct ExperimentalFeaturesSection: View {
    @AppStorage("isExperimentalFeaturesEnabled") private var isExperimentalFeaturesEnabled = false
    @ObservedObject private var playbackController = PlaybackController.shared

    var body: some View {
        InkGroup("Experimental Features") {
            InkRow(
                "Experimental Features",
                note: "Experimental features that might be unstable & bit buggy.",
                isOn: $isExperimentalFeaturesEnabled.animation(.easeInOut(duration: 0.3))
            )
            .onChange(of: isExperimentalFeaturesEnabled) { _, newValue in
                if !newValue {
                    playbackController.isPauseMediaEnabled = false
                }
            }

            if isExperimentalFeaturesEnabled {
                InkRow("Pause Media during recording", isOn: $playbackController.isPauseMediaEnabled)
                    .help("Automatically pause active media playback during recordings and resume afterward.")
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }
}
