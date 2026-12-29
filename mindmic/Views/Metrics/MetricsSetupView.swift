import SwiftUI
import KeyboardShortcuts

struct MetricsSetupView: View {
    @EnvironmentObject private var whisperState: WhisperState
    @EnvironmentObject private var hotkeyManager: HotkeyManager
    @State private var isAccessibilityEnabled = AXIsProcessTrusted()
    @State private var isScreenRecordingEnabled = CGPreflightScreenCaptureAccess()
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Header
                ZStack(alignment: .topLeading) {
                    InkPrintView(art: .mouth.placed(scale: 0.6, x: 226, y: -62, dot: 9, slip: CGPoint(x: -24, y: 20)))
                    InkTitle("Welcome", "to Mindmic", size: 84, tracking: -0.055, leading: 0.84)
                        .padding(.leading, 36)
                        .padding(.top, 40)
                    Text("Complete the setup to get started")
                        .ink(17, line: 24)
                        .foregroundStyle(Ink.soft)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .padding(.leading, 38)
                        .padding(.bottom, 24)
                }
                .frame(height: 297)
                .clipped()
                InkRule(3)
                
                // Setup Steps
                VStack(spacing: 0) {
                    ForEach(0..<4) { index in
                        setupStep(for: index)
                    }
                }
                .padding(.horizontal, 36)
                .padding(.top, 6)
                .frame(maxWidth: 1000)
                
                // Action Button
                actionButton
                    .padding(.horizontal, 36)
                    .padding(.top, 26)
                
                // Help Text
                helpText
                    .padding(.horizontal, 36)
                    .padding(.top, 18)
                    .padding(.bottom, 28)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .inkScroll()
        .background(Ink.paper)
    }
    
    private func setupStep(for index: Int) -> some View {
        let stepInfo: (isCompleted: Bool, title: String, description: String)
        
        switch index {
        case 0:
            stepInfo = (
                isCompleted: hotkeyManager.selectedHotkey1 != .none,
                title: "Set Keyboard Shortcut",
                description: "Use Mindmic anywhere with a shortcut."
            )
        case 1:
            stepInfo = (
                isCompleted: isAccessibilityEnabled,
                title: "Enable Accessibility",
                description: "Paste transcribed text at your cursor."
            )
        case 2:
            stepInfo = (
                isCompleted: isScreenRecordingEnabled,
                title: "Enable Screen Recording",
                description: "Get better transcriptions with screen context."
            )
        default:
            stepInfo = (
                isCompleted: whisperState.currentTranscriptionModel != nil,
                title: "Download Model",
                description: "Choose an AI model to start transcribing."
            )
        }
        
        return VStack(spacing: 0) {
            HStack(spacing: 16) {
                if stepInfo.isCompleted {
                    InkSymbol(.tick, size: 14, weight: 3)
                        .foregroundStyle(Ink.onGreen)
                        .frame(width: 22, height: 22)
                        .background(Ink.green)
                } else {
                    InkCheckbox(isOn: false)
                }
                
                VStack(alignment: .leading, spacing: 1) {
                    Text(stepInfo.title).inkSubheading()
                    Text(stepInfo.description).inkNote()
                }
                Spacer(minLength: 0)
            }
            .frame(height: 71)
            InkRule.row
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(stepInfo.isCompleted ? "Done" : "Not done yet")
    }
    
    private var actionButton: some View {
        InkButton(getActionButtonTitle(), action: handleActionButton)
    }
    
    private func handleActionButton() {
        if isShortcutAndAccessibilityGranted {
            openModelManagement()
        } else {
            // Handle different permission requests based on which one is missing
            if hotkeyManager.selectedHotkey1 == .none {
                openSettings()
            } else if !AXIsProcessTrusted() {
                PermissionManager.requestAccessibilityPermission()
            } else if !CGPreflightScreenCaptureAccess() {
                CGRequestScreenCaptureAccess()
                // After requesting, open system preferences as fallback
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                    NSWorkspace.shared.open(url)
                }
            }
        }
    }
    
    private func getActionButtonTitle() -> String {
        if hotkeyManager.selectedHotkey1 == .none {
            return "Configure Shortcut"
        } else if !AXIsProcessTrusted() {
            return "Enable Accessibility"
        } else if !CGPreflightScreenCaptureAccess() {
            return "Enable Screen Recording"
        } else if whisperState.currentTranscriptionModel == nil {
            return "Download Model"
        }
        return "Get Started"
    }
    
    private var helpText: some View {
        Text("Need help? Check the Help menu for support options")
            .inkNote()
    }
    
    private var isShortcutAndAccessibilityGranted: Bool {
        hotkeyManager.selectedHotkey1 != .none &&
        AXIsProcessTrusted() && 
        CGPreflightScreenCaptureAccess()
    }
    
    private func openSettings() {
        NotificationCenter.default.post(
            name: .navigateToDestination,
            object: nil,
            userInfo: ["destination": "Settings"]
        )
    }
    
    private func openModelManagement() {
        NotificationCenter.default.post(
            name: .navigateToDestination,
            object: nil,
            userInfo: ["destination": "AI Models"]
        )
    }
}

