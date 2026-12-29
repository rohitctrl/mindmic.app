import CoreAudio
import FluidAudio
import SwiftUI
import Testing
@testable import mindmic

@Suite("Onboarding: what the buttons say and do")
struct OnboardingButtonTests {
    private let fresh = OnboardingState()

    @Test("The steps follow each other and end")
    func order() {
        #expect(OnboardingStep.welcome.next == .microphone)
        #expect(OnboardingStep.model.next == .tryOut)
        #expect(OnboardingStep.tryOut.next == nil)
        #expect(OnboardingStep.allCases.count == 7)
    }

    @Test("Welcome starts the tour or ends it")
    func welcome() {
        #expect(fresh.button(for: .welcome) == OnboardingButton("Get Started", .next))
        #expect(fresh.skip(for: .welcome) == OnboardingButton("Skip Tour", .finish))
    }

    @Test("A missing permission can be asked for or skipped", arguments: [OnboardingStep.microphone, .accessibility, .screen])
    func missingAccess(step: OnboardingStep) {
        #expect(fresh.button(for: step) == OnboardingButton("Enable Access", .askForAccess))
        #expect(fresh.skip(for: step) == OnboardingButton("Skip for now", .next))
    }

    @Test("Once access is on there is nothing to skip", arguments: [OnboardingStep.microphone, .accessibility, .screen])
    func access(step: OnboardingStep) {
        let state = OnboardingState(microphone: .allowed, hasAccessibility: true, hasScreenRecording: true)
        #expect(state.button(for: step) == OnboardingButton("Continue", .next))
        #expect(state.skip(for: step) == nil)
    }

    @Test("macOS asks for the microphone only once, after that System Settings has to help")
    func refusedMicrophone() {
        let state = OnboardingState(microphone: .refused)
        #expect(state.button(for: .microphone) == OnboardingButton("Open System Settings", .openMicrophoneSettings))
        #expect(state.skip(for: .microphone) == OnboardingButton("Skip for now", .next))
    }

    @Test("Without a shortcut there is no going on")
    func shortcut() {
        #expect(fresh.button(for: .shortcut) == OnboardingButton("Set Shortcut", .next, isEnabled: false))
        #expect(OnboardingState(hasShortcut: true).button(for: .shortcut) == OnboardingButton("Continue", .next))
        #expect(fresh.skip(for: .shortcut) == nil)
    }

    @Test("The model step follows the download")
    func model() {
        func button(_ model: OnboardingState.Model) -> OnboardingButton { OnboardingState(model: model).button(for: .model) }
        #expect(button(.missing) == OnboardingButton("Download Model", .download))
        #expect(button(.downloading) == OnboardingButton("Downloading", .download, isEnabled: false))
        #expect(button(.failed) == OnboardingButton("Retry", .download))
        #expect(button(.onDisk) == OnboardingButton("Set as Default", .setDefault))
        #expect(button(.ready) == OnboardingButton("Continue", .next))
        for model in [OnboardingState.Model.missing, .downloading, .failed, .onDisk] {
            #expect(OnboardingState(model: model).skip(for: .model) == OnboardingButton("Skip for now", .next))
        }
        #expect(OnboardingState(model: .ready).skip(for: .model) == nil)
    }

    @Test("Setup is complete once there is text")
    func tryOut() {
        #expect(fresh.button(for: .tryOut) == OnboardingButton("Complete Setup", .finish, isEnabled: false))
        #expect(fresh.skip(for: .tryOut) == OnboardingButton("Skip for now", .finish))
        let done = OnboardingState(hasText: true)
        #expect(done.button(for: .tryOut) == OnboardingButton("Complete Setup", .finish))
        #expect(done.skip(for: .tryOut) == nil)
    }
}

@Suite("Onboarding: the state of the model")
struct OnboardingModelTests {
    private func model(downloading: Bool = false, onDisk: Bool = false, isDefault: Bool = false, failed: Bool = false) -> OnboardingState.Model {
        .init(isDownloading: downloading, isOnDisk: onDisk, isDefault: isDefault, hasFailed: failed)
    }

    @Test("A model that is chosen but not on disk is not ready")
    func chosenButMissing() {
        #expect(model(isDefault: true) == .missing)
        #expect(model(isDefault: true, failed: true) == .failed)
    }

    @Test("On disk it only has to be chosen")
    func onDisk() {
        #expect(model(onDisk: true) == .onDisk)
        #expect(model(onDisk: true, isDefault: true) == .ready)
    }

    @Test("A new try hides the old failure, and a file that is there beats it")
    func downloading() {
        #expect(model() == .missing)
        #expect(model(downloading: true, failed: true) == .downloading)
        #expect(model(onDisk: true, isDefault: true, failed: true) == .ready)
    }

    @Test("Progress counts in the unit of the size")
    func progress() {
        #expect(OnboardingState.progress(0.62, of: "547 MB") == "339 of 547 MB")
        #expect(OnboardingState.progress(0, of: "547 MB") == "0 of 547 MB")
        #expect(OnboardingState.progress(1.2, of: "547 MB") == "547 of 547 MB")
        #expect(OnboardingState.progress(0.5, of: "1.5 GB") == "0.8 of 1.5 GB")
        #expect(OnboardingState.progress(0.62, of: "unknown") == "62%")
    }
}

@Suite("Onboarding: the list next to the text area")
struct OnboardingTryOutTests {
    @Test("The bold line is the one to do next")
    func current() {
        #expect(OnboardingTryOut.current(isFocused: false, isRecording: false, hasSpoken: false, hasText: false) == 0)
        #expect(OnboardingTryOut.current(isFocused: true, isRecording: false, hasSpoken: false, hasText: false) == 1)
        #expect(OnboardingTryOut.current(isFocused: true, isRecording: true, hasSpoken: false, hasText: false) == 2)
        #expect(OnboardingTryOut.current(isFocused: true, isRecording: true, hasSpoken: true, hasText: false) == 3)
        // Recording goes on when the text area loses the cursor.
        #expect(OnboardingTryOut.current(isFocused: false, isRecording: true, hasSpoken: false, hasText: false) == 2)
        #expect(OnboardingTryOut.current(isFocused: true, isRecording: false, hasSpoken: true, hasText: true) == nil)
    }
}

@Suite("Onboarding: the key on the poster")
struct OnboardingKeyTests {
    @Test("Shows the sign of the chosen key")
    func signs() {
        #expect(OnboardingKey.sign(for: "Right Option (\u{2325})") == "\u{2325}")
        #expect(OnboardingKey.sign(for: "Right Command (\u{2318})") == "\u{2318}")
        #expect(OnboardingKey.sign(for: "Fn") == "fn")
    }

    @Test("The name goes without the sign")
    func names() {
        #expect(OnboardingKey.name(for: "Right Option (\u{2325})") == "Right Option")
        #expect(OnboardingKey.name(for: "Fn") == "Fn")
        #expect(OnboardingKey.name(for: "Custom") == "Custom")
    }

    @Test("Every sign fits on the key", arguments: ["\u{2325}", "\u{2303}", "\u{2318}", "\u{21E7}", "fn", "\u{2303}\u{2325}\u{21E7}\u{2318}Space", "\u{2325}V", ""])
    func fits(sign: String) {
        let cap = CGRect(x: 490, y: 230, width: 300, height: 270)
        let face = OnboardingKey.face(for: sign)
        #expect(face.isEmpty == sign.isEmpty)
        if !sign.isEmpty { #expect(cap.insetBy(dx: 30, dy: 30).contains(face.boundingRect)) }
    }
}

@Suite("Onboarding: bars that move with the voice")
struct VoiceBarsTests {
    @Test("At rest the bars stand as drawn")
    func rest() {
        #expect(VoiceBars.resting.count == 15)
        #expect(abs(VoiceBars.resting[0] - 40) < 0.001)
        #expect(VoiceBars.resting.allSatisfy { (40...370).contains($0) })
    }

    @Test("A new level comes in at the left and moves on")
    func travels() {
        var bars = VoiceBars()
        bars.hear(1)
        #expect(bars.heights[0] == 370)
        #expect(bars.heights[1] == 40)
        bars.hear(0)
        #expect(bars.heights[0] == 40)
        #expect(bars.heights[1] == 370)
        #expect(bars.heights.count == 15)
    }

    @Test("Room noise and odd levels stay in range", arguments: [-1, 0, 0.2, 0.3, 0.7, 1, 4, .nan])
    func range(level: Double) {
        var bars = VoiceBars()
        bars.hear(level)
        #expect((40...370).contains(bars.heights[0]))
        if level <= 0.3 { #expect(bars.heights[0] == 40) }
    }

    @Test("Only a clear voice counts as speaking")
    func speaking() {
        #expect(!VoiceBars.isVoice(0.3))
        #expect(VoiceBars.isVoice(0.6))
    }
}

@Suite("Onboarding: ink that fills the stack")
struct LoadArtTests {
    @Test("Empty, half and full")
    func fills() {
        let full = InkArt.load.pink.outline.boundingRect
        #expect(InkArt.load(filled: 0).pink.outline.boundingRect.height < 1)
        let half = InkArt.load(filled: 0.5).pink.outline.boundingRect
        #expect(abs(half.maxY - full.maxY) < 1)
        #expect(half.minY > full.minY + 100 && half.minY < full.maxY - 100)
        #expect(abs(InkArt.load(filled: 1).pink.outline.boundingRect.minY - full.minY) < 1)
        #expect(abs(InkArt.load(filled: 7).pink.outline.boundingRect.minY - full.minY) < 1)
    }

    @Test("The loose dots always show the whole stack")
    func dots() {
        #expect(InkArt.load(filled: 0).dots.boundingRect == InkArt.load.pink.outline.boundingRect)
    }
}

@Suite("Windows on a small screen")
struct WindowSizeTests {
    @Test("The smallest windows fit a 1280 by 720 screen under the menu bar", arguments: [WindowManager.smallestPage, WindowManager.smallestOnboarding])
    func fitsSmallScreen(page: NSSize) {
        #expect(page.width <= 1280)
        #expect(page.height + WindowManager.titleBarHeight <= 689)
    }
}

@Suite("Onboarding: the first microphone")
struct FirstMicrophoneTests {
    private let earbuds = (id: AudioDeviceID(1), uid: "64-8F-00-00-00-00:input", name: "Earbuds")
    private let builtIn = (id: AudioDeviceID(2), uid: "BuiltInMicrophoneDevice", name: "MacBook Air Microphone")

    @Test("The Mac's own microphone comes before connected earbuds")
    func prefersBuiltIn() {
        #expect(OnboardingMicrophonePicker.firstChoice(of: [earbuds, builtIn]) == 2)
    }

    @Test("Without one, the first microphone is used")
    func fallsBack() {
        #expect(OnboardingMicrophonePicker.firstChoice(of: [earbuds]) == 1)
        #expect(OnboardingMicrophonePicker.firstChoice(of: []) == nil)
    }
}

@Suite("Shortcut keys on offer")
struct ShortcutKeyTests {
    @Test("Right Control is not offered, Mac laptops have no such key")
    func noRightControl() {
        #expect(!HotkeyManager.HotkeyOption.allCases.contains { $0.displayName.contains("Right Control") })
    }
}

@Suite("Onboarding: the first model")
struct FirstModelTests {
    @Test("Setup offers Parakeet V3, without the Experimental label")
    @MainActor func parakeet() {
        #expect(OnboardingView.firstModel.displayName == "Parakeet V3")
        #expect(!OnboardingView.firstModel.isExperimental)
    }

    @Test("The bar shows the download only, not the preparation after it", arguments: [(0, 0), (0.25, 0.5), (0.5, 1), (0.8, 1)])
    func progress(all: Double, download: Double) {
        #expect(WhisperState.downloadedPart(of: DownloadProgress(fractionCompleted: all, phase: .listing)) == download)
    }
}
