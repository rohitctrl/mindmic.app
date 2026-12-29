import SwiftUI

/// The first start: seven posters with one thing to do under each.
struct OnboardingView: View {
    @Binding var hasCompletedOnboarding: Bool
    @EnvironmentObject private var hotkeyManager: HotkeyManager
    @EnvironmentObject private var whisperState: WhisperState
    @ObservedObject private var audioDevices = AudioDeviceManager.shared
    @StateObject private var permissions: PermissionManager
    @State private var step: OnboardingStep
    @State private var isDownloading = false
    @State private var downloadFailed = false
    @State private var transcribedText = ""
    @State private var isWriting = false
    @State private var hasSpoken = false

    static let firstModel = PredefinedModels.models.first { $0.name == "parakeet-tdt-0.6b-v3" } as! ParakeetModel
    private let model = Self.firstModel

    init(hasCompletedOnboarding: Binding<Bool>, step: OnboardingStep = .welcome, permissions: @autoclosure @escaping () -> PermissionManager = PermissionManager()) {
        _hasCompletedOnboarding = hasCompletedOnboarding
        _step = State(initialValue: step)
        _permissions = StateObject(wrappedValue: permissions())
    }

    var body: some View {
        GeometryReader { proxy in
            let scale = min(proxy.size.width / InkArt.onboardingSize.width, proxy.size.height / InkArt.onboardingSize.height)
            ZStack(alignment: .topLeading) {
                Ink.paper
                poster(in: proxy.size)
                InkTitle(lines: step.title, size: (step == .tryOut ? 92 : 104) * scale, tracking: -0.055, leading: 0.84)
                    .padding(.leading, 44)
                    .padding(.top, 62 * scale)
                Text("\(step.rawValue + 1)/\(OnboardingStep.allCases.count)")
                    .ink(22, .heavy)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, 44)
                    .padding(.top, 26)
                    .accessibilityLabel("Step \(step.rawValue + 1) of \(OnboardingStep.allCases.count)")
                panel
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
        }
        .ignoresSafeArea()
        .foregroundStyle(Ink.ink)
        .tint(Ink.hot)
        .task(id: step) { await watchPermission() }
        .onAppear { audioDevices.loadAvailableDevices() }
    }

    // MARK: - Poster

    @ViewBuilder
    private func poster(in size: CGSize) -> some View {
        if step == .tryOut {
            VoicePoster(recorder: whisperState.recorder, isRecording: isRecording, size: size, hasSpoken: $hasSpoken)
        } else {
            OnboardingPoster(step: step, sign: sign, filled: filled, size: size)
                .id(step)
        }
    }

    private var sign: String {
        guard hotkeyManager.selectedHotkey1 == .custom else {
            return hotkeyManager.selectedHotkey1 == .none ? "" : OnboardingKey.sign(for: hotkeyManager.selectedHotkey1.displayName)
        }
        return OnboardingShortcutPanel.customShortcut
    }

    /// How full the stack of ink is.
    private var filled: CGFloat {
        switch state.model {
        case .missing, .failed: 0
        case .downloading: downloaded
        case .onDisk, .ready: 1
        }
    }

    // MARK: - Panel

    private var panel: some View {
        VStack(spacing: 0) {
            InkRule(3)
            HStack(spacing: 44) {
                VStack(alignment: .leading, spacing: 18) {
                    if step == .tryOut {
                        OnboardingTryOutList(current: OnboardingTryOut.current(
                            isFocused: isWriting, isRecording: isRecording, hasSpoken: hasSpoken, hasText: state.hasText
                        ))
                        OnboardingShortcutChip(hotkey: hotkeyManager.selectedHotkey1)
                    } else {
                        Text(step.text)
                            .ink(18, line: 25)
                            .inkSoft()
                            .fixedSize(horizontal: false, vertical: true)
                        if hasContent { buttons }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 18) {
                    content
                    if !hasContent || step == .tryOut { buttons }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 44)
            .padding(.vertical, 30)
            .frame(minHeight: 187)
        }
        .background(Ink.paper)
    }

    /// Whether the right column shows more than the buttons.
    private var hasContent: Bool {
        switch step {
        case .welcome: false
        case .microphone, .accessibility, .screen: state.hasAccess(for: step)
        case .shortcut, .model, .tryOut: true
        }
    }

    @ViewBuilder
    private var content: some View {
        if hasContent {
            switch step {
            case .welcome: EmptyView()
            case .microphone: OnboardingMicrophonePicker(devices: audioDevices)
            case .accessibility, .screen: OnboardingAccessNote()
            case .shortcut: OnboardingShortcutPanel(hotkeyManager: hotkeyManager)
            case .model: OnboardingModelBox(model: model, state: state.model, progress: downloaded)
            case .tryOut: OnboardingTextArea(text: $transcribedText, isWriting: $isWriting)
            }
        }
    }

    private var buttons: some View {
        HStack(spacing: 22) {
            let main = state.button(for: step)
            InkButton(main.title, size: .huge, height: 58) { perform(main.action) }
                .disabled(!main.isEnabled)
            if let skip = state.skip(for: step) {
                Button(skip.title) { perform(skip.action) }
                    .buttonStyle(OnboardingSkipStyle())
            }
        }
    }

    // MARK: - State

    private var isRecording: Bool { whisperState.recordingState == .recording }

    private var downloaded: Double { whisperState.downloadProgress[model.name] ?? 0 }

    private var state: OnboardingState {
        OnboardingState(
            microphone: microphone,
            hasAccessibility: permissions.isAccessibilityEnabled,
            hasScreenRecording: permissions.isScreenRecordingEnabled,
            hasShortcut: !sign.isEmpty,
            model: .init(
                isDownloading: isDownloading,
                isOnDisk: isOnDisk,
                isDefault: whisperState.currentTranscriptionModel?.name == model.name,
                hasFailed: downloadFailed
            ),
            hasText: !transcribedText.isEmpty
        )
    }

    private var microphone: OnboardingState.Microphone {
        switch permissions.audioPermissionStatus {
        case .authorized: .allowed
        case .notDetermined: .missing
        default: .refused
        }
    }

    private var isOnDisk: Bool { whisperState.isParakeetModelDownloaded(model) }

    // MARK: - Actions

    private func perform(_ action: OnboardingButton.Action) {
        switch action {
        case .next:
            guard let next = step.next else { return }
            step = next
            AccessibilityNotification.ScreenChanged().post()
        case .finish: hasCompletedOnboarding = true
        case .askForAccess: askForAccess()
        case .openMicrophoneSettings: openSettings("Privacy_Microphone")
        case .download: download()
        case .setDefault: whisperState.setDefaultTranscriptionModel(model)
        }
    }

    private func askForAccess() {
        switch step {
        case .microphone:
            permissions.requestAudioPermission()
        case .accessibility:
            let options: NSDictionary = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
            AXIsProcessTrustedWithOptions(options)
        case .screen:
            permissions.requestScreenRecordingPermission()
            // Also open System Settings, because macOS shows its question only once.
            openSettings("Privacy_ScreenCapture")
        default: break
        }
    }

    private func openSettings(_ pane: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Access is given in System Settings, so look again and again while its step is on screen.
    private func watchPermission() async {
        while !Task.isCancelled {
            switch step {
            case .microphone where !state.hasAccess(for: step): permissions.checkAudioPermissionStatus()
            case .accessibility where !state.hasAccess(for: step): permissions.checkAccessibilityPermissions()
            case .screen where !state.hasAccess(for: step): permissions.checkScreenRecordingPermission()
            default: return
            }
            try? await Task.sleep(for: .seconds(0.5))
        }
    }

    /// The download goes on when its step is skipped, and the model becomes the default once it is there.
    private func download() {
        isDownloading = true
        downloadFailed = false
        Task {
            await whisperState.downloadParakeetModel(model)
            if isOnDisk {
                whisperState.setDefaultTranscriptionModel(model)
            } else {
                downloadFailed = true
            }
            isDownloading = false
        }
    }
}

/// Quiet text next to the main button.
private struct OnboardingSkipStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration) }

    private struct Face: View {
        let configuration: Configuration
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .font(InkFont.font(15))
                .underline(isHovered)
                .foregroundStyle(isHovered ? Ink.ink : Ink.soft)
                .padding(.vertical, 10)
                .contentShape(Rectangle())
                .opacity(configuration.isPressed ? 0.75 : 1)
                .onHover { isHovered = $0 }
        }
    }
}
