import SwiftUI

// MARK: - Shared Popover State
enum ActivePopoverState {
    case none
    case enhancement
    case power
}

// MARK: - Buttons

/// One of the two buttons of the recorder. It lights up while its menu is open.
private struct RecorderButton: View {
    enum Picture {
        case icon(InkIcon)
        case emoji(String)
    }

    let picture: Picture
    let name: String
    let value: String
    let size: CGSize
    let isDimmed: Bool
    let isOpen: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                switch picture {
                case let .icon(icon): InkSymbol(icon, size: 14).foregroundStyle(RecorderInk.text)
                case let .emoji(emoji): Text(emoji).font(.system(size: 13.5))
                }
            }
            .opacity(isDimmed ? 0.45 : 1)
            .frame(width: size.width, height: size.height)
            .background(isOpen ? RecorderInk.text.opacity(0.14) : .clear)
        }
        .buttonStyle(InkBareStyle())
        .accessibilityLabel(name)
        .accessibilityValue(value)
    }
}

// MARK: - Prompt Button Component
struct RecorderPromptButton: View {
    @EnvironmentObject private var enhancementService: AIEnhancementService
    @Binding var activePopover: ActivePopoverState
    let size: CGSize
    @State private var isHoveringEnhancement: Bool = false
    @State private var isHoveringEnhancementPopover: Bool = false
    @State private var enhancementDismissWorkItem: DispatchWorkItem?

    var body: some View {
        let prompt = enhancementService.activePrompt ?? enhancementService.allPrompts.first(where: { $0.id == PredefinedPrompts.defaultPromptId })
        RecorderButton(
            picture: .icon(prompt?.icon.ink ?? .seal),
            name: "Enhancement Prompt",
            value: enhancementService.isEnhancementEnabled ? prompt?.title ?? "" : "Off",
            size: size,
            isDimmed: !enhancementService.isEnhancementEnabled,
            isOpen: activePopover == .enhancement
        ) {
            if enhancementService.isEnhancementEnabled {
                activePopover = activePopover == .enhancement ? .none : .enhancement
            } else {
                enhancementService.isEnhancementEnabled = true
            }
        }
        .onHover {
            isHoveringEnhancement = $0
            syncEnhancementPopoverVisibility()
        }
        .recorderMenu("Enhancement Prompt", isPresented: activePopover == .enhancement) {
            EnhancementPromptPopover()
                .environmentObject(enhancementService)
                .onHover {
                    isHoveringEnhancementPopover = $0
                    syncEnhancementPopoverVisibility()
                }
        }
    }

    private func syncEnhancementPopoverVisibility() {
        let shouldShow = isHoveringEnhancement || isHoveringEnhancementPopover
        if shouldShow {
            enhancementDismissWorkItem?.cancel()
            enhancementDismissWorkItem = nil
            activePopover = .enhancement
        } else {
            enhancementDismissWorkItem?.cancel()
            let work = DispatchWorkItem { [activePopoverBinding = $activePopover] in
                if activePopoverBinding.wrappedValue == .enhancement {
                    activePopoverBinding.wrappedValue = .none
                }
            }
            enhancementDismissWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
        }
    }
}

// MARK: - Power Mode Button Component
struct RecorderPowerModeButton: View {
    @ObservedObject private var powerModeManager = PowerModeManager.shared
    @Binding var activePopover: ActivePopoverState
    let size: CGSize
    @State private var isHoveringPower: Bool = false
    @State private var isHoveringPowerPopover: Bool = false
    @State private var powerDismissWorkItem: DispatchWorkItem?

    var body: some View {
        let isEmpty = powerModeManager.enabledConfigurations.isEmpty
        let active = isEmpty ? nil : powerModeManager.currentActiveConfiguration
        RecorderButton(
            picture: active.map { .emoji($0.emoji) } ?? .icon(.star),
            name: "Power Mode",
            value: active?.name ?? "",
            size: size,
            isDimmed: isEmpty,
            isOpen: activePopover == .power
        ) {
            activePopover = activePopover == .power ? .none : .power
        }
        .disabled(isEmpty)
        .onHover {
            isHoveringPower = $0
            syncPowerPopoverVisibility()
        }
        .recorderMenu("Select Power Mode", isPresented: activePopover == .power) {
            PowerModePopover()
                .onHover {
                    isHoveringPowerPopover = $0
                    syncPowerPopoverVisibility()
                }
        }
    }

    private func syncPowerPopoverVisibility() {
        let shouldShow = isHoveringPower || isHoveringPowerPopover
        if shouldShow {
            powerDismissWorkItem?.cancel()
            powerDismissWorkItem = nil
            activePopover = .power
        } else {
            powerDismissWorkItem?.cancel()
            let work = DispatchWorkItem { [activePopoverBinding = $activePopover] in
                if activePopoverBinding.wrappedValue == .power {
                    activePopoverBinding.wrappedValue = .none
                }
            }
            powerDismissWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
        }
    }
}

// MARK: - Progress Animation Component
struct ProgressAnimation: View {
    @State private var currentDot = 0
    @State private var timer: Timer?
    let animationSpeed: Double

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<5, id: \.self) { index in
                Circle()
                    .fill(index <= currentDot ? RecorderInk.pink : RecorderInk.dim)
                    .frame(width: 3.5, height: 3.5)
            }
        }
        .onAppear {
            timer = Timer.scheduledTimer(withTimeInterval: animationSpeed, repeats: true) { _ in
                currentDot = (currentDot + 1) % 7
                if currentDot >= 5 { currentDot = -1 }
            }
        }
        .onDisappear {
            timer?.invalidate()
            timer = nil
        }
    }
}

// MARK: - Status Display Component
struct RecorderStatusDisplay: View {
    let currentState: RecordingState
    let audioMeter: AudioMeter
    let menuBarHeight: CGFloat?

    init(currentState: RecordingState, audioMeter: AudioMeter, menuBarHeight: CGFloat? = nil) {
        self.currentState = currentState
        self.audioMeter = audioMeter
        self.menuBarHeight = menuBarHeight
    }

    var body: some View {
        Group {
            if currentState == .enhancing {
                working("Enhancing", speed: 0.15)
            } else if currentState == .transcribing {
                working("Transcribing", speed: 0.12)
            } else if currentState == .recording {
                AudioVisualizer(
                    audioMeter: audioMeter,
                    color: RecorderInk.pink,
                    isActive: currentState == .recording
                )
                .scaleEffect(y: barScale, anchor: .center)
            } else {
                StaticVisualizer(color: RecorderInk.pink)
                    .scaleEffect(y: barScale, anchor: .center)
            }
        }
    }

    /// The bars get lower in a low menu bar.
    private var barScale: CGFloat {
        guard let menuBarHeight else { return 1 }
        return min(1, (menuBarHeight - 8) / 25)
    }

    private func working(_ text: String, speed: Double) -> some View {
        VStack(spacing: 2) {
            Text(text)
                .ink(11, .semibold, tracking: -0.01, line: 14)
                .foregroundStyle(RecorderInk.text)
                .lineLimit(1)
                .minimumScaleFactor(0.5)

            ProgressAnimation(animationSpeed: speed)
        }
    }
}
