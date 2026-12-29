import SwiftUI

struct MiniRecorderView: View {
    @ObservedObject var whisperState: WhisperState
    @ObservedObject var recorder: Recorder
    @EnvironmentObject var windowManager: MiniWindowManager
    @EnvironmentObject private var enhancementService: AIEnhancementService

    @State private var activePopover: ActivePopoverState = .none

    /// The block of ink. The pink slab behind it slipped down to the right.
    static let block = CGSize(width: 184, height: 40)
    static let slip: CGFloat = 4

    private static let buttonSize = CGSize(width: 42, height: block.height)

    var body: some View {
        Group {
            if windowManager.isVisible {
                HStack(spacing: 0) {
                    RecorderPromptButton(activePopover: $activePopover, size: Self.buttonSize)

                    RecorderStatusDisplay(
                        currentState: whisperState.recordingState,
                        audioMeter: recorder.audioMeter
                    )
                    .frame(maxWidth: .infinity)

                    RecorderPowerModeButton(activePopover: $activePopover, size: Self.buttonSize)
                }
                .frame(width: Self.block.width, height: Self.block.height)
                .background(RecorderInk.ground)
                .background(RecorderInk.pink.offset(x: Self.slip, y: Self.slip))
                .padding([.trailing, .bottom], Self.slip)
                .background { LiveTextAnchor(live: whisperState.liveTranscriber, isCovered: activePopover != .none) }
            }
        }
    }
}
