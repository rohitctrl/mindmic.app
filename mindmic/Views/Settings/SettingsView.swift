import SwiftUI
import Cocoa
import KeyboardShortcuts
import LaunchAtLogin
import AVFoundation

struct SettingsView: View {
    @EnvironmentObject private var updaterViewModel: UpdaterViewModel
    @EnvironmentObject private var menuBarManager: MenuBarManager
    @EnvironmentObject private var hotkeyManager: HotkeyManager
    @EnvironmentObject private var whisperState: WhisperState
    @EnvironmentObject private var enhancementService: AIEnhancementService
    @ObservedObject private var mediaController = MediaController.shared
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = true
    @AppStorage("autoUpdateCheck") private var autoUpdateCheck = true
    @AppStorage("enableAnnouncements") private var enableAnnouncements = true
    @AppStorage("isSoundFeedbackEnabled") private var isSoundFeedbackEnabled = true
    @AppStorage("preserveTranscriptInClipboard") private var preserveTranscriptInClipboard = false
    @AppStorage(TextTyper.settingKey) private var typesInsteadOfPaste = false
    @AppStorage("UseAppleScriptPaste") private var useAppleScriptPaste = false
    @AppStorage(SoundManager.volumeKey) private var soundVolume = SoundManager.Volume.normal
    @AppStorage(LiveTranscriber.settingKey) private var showLiveText = true
    @State private var showResetOnboardingAlert = false
    @State private var isCustomCancelEnabled = false

    var body: some View {
        InkPage {
            InkHeader("Settings", art: .key)
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                shortcutsSection
                otherShortcutsSection
                feedbackSection
                PowerModeSettingsSection()
                ExperimentalFeaturesSection()
                recorderStyleSection
                pasteMethodSection
                generalSection
                InkGroup("Data & Privacy", note: "Control transcript history and storage") {
                    AudioCleanupSettingsView()
                }
                dataManagementSection
                LegalSettingsSection()
            }
            .padding(.horizontal, 36)
            .padding(.bottom, 12)
        }
        .onAppear {
            isCustomCancelEnabled = KeyboardShortcuts.getShortcut(for: .cancelRecorder) != nil
        }
        .inkAlert(
            "Reset Onboarding",
            message: "Are you sure you want to reset the onboarding? You'll see the introduction screens again the next time you launch the app.",
            isPresented: $showResetOnboardingAlert,
            actions: [.cancel, InkAlertAction("Reset", .destructive) {
                // Defer state change to avoid layout issues while alert dismisses
                DispatchQueue.main.async {
                    hasCompletedOnboarding = false
                }
            }]
        )
    }

    private var shortcutsSection: some View {
        InkGroup("Mindmic Shortcuts", note: "Choose how you want to trigger Mindmic", isFirst: true) {
            hotkeyRow(
                title: "Hotkey 1",
                binding: $hotkeyManager.selectedHotkey1,
                shortcutName: .toggleMiniRecorder
            )

            if hotkeyManager.selectedHotkey2 != .none {
                hotkeyRow(
                    title: "Hotkey 2",
                    binding: $hotkeyManager.selectedHotkey2,
                    shortcutName: .toggleMiniRecorder2,
                    onRemove: {
                        withAnimation { hotkeyManager.selectedHotkey2 = .none }
                    }
                )
            }

            if hotkeyManager.selectedHotkey1 != .none && hotkeyManager.selectedHotkey2 == .none {
                InkRule.row
                InkButton("Add another hotkey", icon: .plus, kind: .outlined, size: .medium) {
                    withAnimation { hotkeyManager.selectedHotkey2 = .rightOption }
                }
                .padding(.top, 10)
            }

            if hotkeyManager.selectedHotkey1.isModifierKey || hotkeyManager.selectedHotkey2.isModifierKey {
                InkRow("Double tap to start", note: "Prevents recordings by accident. One tap still stops. Custom shortcuts are not affected.", isOn: $hotkeyManager.needsDoubleTap)
            }

            Text("Quick tap to start hands-free recording (tap again to stop). Press and hold for push-to-talk (release to stop recording).")
                .inkNote()
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
                .padding(.bottom, 4)
        }
    }

    private var otherShortcutsSection: some View {
        InkGroup("Other App Shortcuts", note: "Additional shortcuts for Mindmic") {
            shortcutRow(
                "Ask the Assistant",
                name: .askAssistant,
                info: "Press it, ask a question, and press it again. The answer opens in a small window, where you can ask follow up questions. Text you have selected is sent along. It uses the AI provider from the Enhancement page."
            )
            shortcutRow(
                "Quick History",
                name: .quickHistory,
                info: "Opens a small window over any app, where you can search your transcripts and paste one."
            )
            shortcutRow(
                "Paste Last Transcript(Original)",
                name: .pasteLastTranscription,
                info: "Shortcut for pasting the most recent transcription."
            )
            shortcutRow(
                "Paste Last Transcript(Enhanced)",
                name: .pasteLastEnhancement,
                info: "Pastes the enhanced transcript if available, otherwise falls back to the original."
            )
            shortcutRow(
                "Retry Last Transcription",
                name: .retryLastTranscription,
                info: "Re-transcribe the last recorded audio using the current model and copy the result."
            )

            // Custom Cancel Shortcut
            InkRow(
                "Custom Cancel Shortcut",
                info: InkInfo(title: "Dismiss Recording", message: "Shortcut for cancelling the current recording session. Default: double-tap Escape."),
                isOn: $isCustomCancelEnabled.animation()
            )
            .onChange(of: isCustomCancelEnabled) { _, newValue in
                if !newValue {
                    KeyboardShortcuts.setShortcut(nil, for: .cancelRecorder)
                }
            }

            if isCustomCancelEnabled {
                InkRow("Cancel Shortcut") {
                    InkShortcutRecorder("Cancel Shortcut", name: .cancelRecorder)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            // Middle-Click Toggle
            InkRow(
                "Mouse Button Toggle",
                info: InkInfo(title: "Mouse Button Toggle", message: "Use a mouse button to start and stop a recording. The button still does what it normally does in the app you are in, so Back also goes back."),
                isOn: $hotkeyManager.isMiddleClickToggleEnabled.animation()
            )

            if hotkeyManager.isMiddleClickToggleEnabled {
                InkRow("Mouse Button") {
                    InkPicker(title: "Mouse Button", value: Self.mouseButtonName(hotkeyManager.mouseButton), selection: $hotkeyManager.mouseButton, width: 180, options: (2...7).map { InkOption($0, Self.mouseButtonName($0)) })
                }
                .transition(.opacity.combined(with: .move(edge: .top)))

                InkRow("Activation Delay") {
                    HStack(spacing: 8) {
                        InkNumberField(name: "Activation Delay in milliseconds", value: $hotkeyManager.middleClickActivationDelay, width: 72)
                        Text("ms").inkBody()
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private var feedbackSection: some View {
        InkGroup("Recording Feedback", note: "Customize app & system feedback") {
            InkRow("Sound feedback", isOn: $isSoundFeedbackEnabled)
            if isSoundFeedbackEnabled {
                InkRow("Sound volume") {
                    InkPicker(title: "Sound volume", value: soundVolume.rawValue, selection: $soundVolume, width: 150, options: SoundManager.Volume.allCases.map { InkOption($0, $0.rawValue) })
                        .onChange(of: soundVolume) { SoundManager.shared.playStartSound() }
                }
            }
            InkRow("Mute system audio during recording", isOn: $mediaController.isSystemMuteEnabled)
                .help("Automatically mute system audio when recording starts and restore when recording stops")
            InkRow("Preserve transcript in clipboard", isOn: $preserveTranscriptInClipboard)
                .help("Keep the transcribed text in clipboard instead of restoring the original clipboard content")
        }
    }

    private var recorderStyleSection: some View {
        InkGroup("Recorder Style", note: "Choose your preferred recorder interface") {
            Text("Select how you want the recorder to appear on your screen.")
                .inkNote(15)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 16) {
                RecorderStyleCard(title: "Notch Recorder", style: .notch, isSelected: whisperState.recorderType == "notch") {
                    whisperState.recorderType = "notch"
                }
                RecorderStyleCard(title: "Mini Recorder", style: .mini, isSelected: whisperState.recorderType == "mini") {
                    whisperState.recorderType = "mini"
                }
            }
            .padding(.top, 12)
            .padding(.bottom, 16)

            InkRow("Show words while you speak", note: "Works with Parakeet. The final text is still made from the whole recording.", isOn: $showLiveText)
        }
    }

    private enum PasteMethod: String, CaseIterable {
        case paste = "Paste"
        case appleScript = "AppleScript paste"
        case typing = "Type the text"

        var note: String {
            switch self {
            case .paste: "Works in almost every app."
            case .appleScript: "For keyboard layouts that are not standard."
            case .typing: "For remote desktops and apps that do not take a paste. Slower with long texts. For a remote desktop, use the same keyboard layout on both computers."
            }
        }
    }

    private var pasteMethod: PasteMethod {
        typesInsteadOfPaste ? .typing : useAppleScriptPaste ? .appleScript : .paste
    }

    private var pasteMethodSection: some View {
        InkGroup("Paste Method", note: "Choose how text is pasted") {
            InkRow("Method", note: pasteMethod.note) {
                InkPicker(title: "Paste Method", value: pasteMethod.rawValue, selection: Binding(get: { pasteMethod }, set: { method in
                    useAppleScriptPaste = method == .appleScript
                    typesInsteadOfPaste = method == .typing
                }), width: 200, options: PasteMethod.allCases.map { InkOption($0, $0.rawValue) })
            }
        }
    }

    private var generalSection: some View {
        InkGroup("General", note: "Appearance, startup, and updates") {
            InkRow("Hide Dock Icon (Menu Bar Only)", isOn: $menuBarManager.isMenuBarOnly)
            InkRow("Launch at login") {
                LaunchAtLogin.Toggle().toggleStyle(.ink)
            }
            InkRow("Enable automatic update checks", isOn: $autoUpdateCheck)
                .onChange(of: autoUpdateCheck) { _, newValue in
                    updaterViewModel.toggleAutoUpdates(newValue)
                }
            InkRow("Show app announcements", isOn: $enableAnnouncements)
                .onChange(of: enableAnnouncements) { _, newValue in
                    if newValue {
                        AnnouncementsService.shared.start()
                    } else {
                        AnnouncementsService.shared.stop()
                    }
                }
            InkRule.row
            HStack(spacing: 10) {
                InkButton("Check for Updates Now", kind: .outlined, size: .medium) {
                    updaterViewModel.checkForUpdates()
                }
                .disabled(!updaterViewModel.canCheckForUpdates)
                InkButton("Reset Onboarding", icon: .redo, kind: .outlined, size: .medium) {
                    showResetOnboardingAlert = true
                }
            }
            .padding(.top, 14)
            .padding(.bottom, 6)
        }
    }

    private var dataManagementSection: some View {
        InkGroup("Data Management", note: "Import or export your settings") {
            Text("Export your custom prompts, power modes, word replacements, keyboard shortcuts, and app preferences to a backup file. API keys are not included in the export.")
                .inkNote(15)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                InkButton("Import Settings...", icon: .folder, kind: .outlined, size: .medium) {
                    ImportExportService.shared.importSettings(
                        enhancementService: enhancementService,
                        whisperPrompt: whisperState.whisperPrompt,
                        hotkeyManager: hotkeyManager,
                        menuBarManager: menuBarManager,
                        mediaController: MediaController.shared,
                        playbackController: PlaybackController.shared,
                        soundManager: SoundManager.shared,
                        whisperState: whisperState
                    )
                }

                InkButton("Export Settings...", icon: .save, kind: .outlined, size: .medium) {
                    ImportExportService.shared.exportSettings(
                        enhancementService: enhancementService,
                        whisperPrompt: whisperState.whisperPrompt,
                        hotkeyManager: hotkeyManager,
                        menuBarManager: menuBarManager,
                        mediaController: MediaController.shared,
                        playbackController: PlaybackController.shared,
                        soundManager: SoundManager.shared,
                        whisperState: whisperState
                    )
                }
            }
            .padding(.top, 14)
            .padding(.bottom, 4)
        }
    }

    private static func mouseButtonName(_ button: Int) -> String {
        switch button {
        case 2: "Middle"
        case 3: "Back"
        case 4: "Forward"
        default: "Button \(button + 1)"
        }
    }

    private func shortcutRow(_ title: String, name: KeyboardShortcuts.Name, info: String) -> some View {
        InkRow(title, info: InkInfo(title: title, message: info)) {
            InkShortcutRecorder(title, name: name)
        }
    }

    private func hotkeyRow(
        title: String,
        binding: Binding<HotkeyManager.HotkeyOption>,
        shortcutName: KeyboardShortcuts.Name,
        onRemove: (() -> Void)? = nil
    ) -> some View {
        InkRow(title) {
            HStack(spacing: 8) {
                if binding.wrappedValue == .custom {
                    InkShortcutRecorder(title, name: shortcutName)
                }

                InkPicker(
                    title: title,
                    value: binding.wrappedValue.displayName,
                    selection: binding,
                    width: binding.wrappedValue == .custom ? 120 : 222,
                    options: HotkeyManager.HotkeyOption.allCases.map { InkOption($0, $0.displayName) }
                )

                if let onRemove {
                    InkButton(icon: .minus, name: "Remove \(title)", height: 40, action: onRemove)
                }
            }
        }
    }
}

/// One of the two recorders as a small picture, to choose from.
private struct RecorderStyleCard: View {
    enum Style { case notch, mini }

    let title: String
    let style: Style
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                picture
                    .frame(width: 206, height: 112)
                    .background(isSelected ? Ink.pink : Ink.track)
                    .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
                HStack(spacing: 9) {
                    InkRadio(isOn: isSelected)
                    Text(title).inkLabel()
                }
            }
        }
        .buttonStyle(InkBareStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var picture: some View {
        Canvas { context, _ in
            context.translateBy(x: 2, y: 2)
            let ink = GraphicsContext.Shading.color(Ink.Shades.ink.fixed)
            let dots = GraphicsContext.Shading.color(Ink.Shades.onInk.fixed)
            func bars(from x: CGFloat, middle: CGFloat, _ heights: [CGFloat]) {
                for (index, height) in heights.enumerated() {
                    let bar = CGRect(x: x + CGFloat(index) * 5, y: middle - height / 2, width: 3, height: height)
                    context.fill(Path(bar), with: .color(Ink.Shades.pink.fixed))
                }
            }
            func dot(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) {
                context.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)), with: dots)
            }
            switch style {
            case .notch:
                context.fill(SVGPath.path("M0 0H202V6H172V20Q172 28 164 28H38Q30 28 30 20V6H0Z"), with: ink)
                bars(from: 138, middle: 14, [6, 12, 9, 14, 7, 10])
                dot(44, 14, 4)
                dot(58, 14, 4)
            case .mini:
                context.fill(Path(CGRect(x: 41, y: 60, width: 120, height: 30)), with: ink)
                bars(from: 78, middle: 75, [6, 12, 18, 10, 20, 14, 8, 16, 11, 6])
                dot(56, 75, 4.5)
                dot(146, 75, 4.5)
            }
        }
    }
}
