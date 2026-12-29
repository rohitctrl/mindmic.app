import SwiftUI
import AVFoundation
import Cocoa
import KeyboardShortcuts

class PermissionManager: ObservableObject {
    @Published var audioPermissionStatus = AVCaptureDevice.authorizationStatus(for: .audio)
    @Published var isAccessibilityEnabled = false
    @Published var isScreenRecordingEnabled = false
    @Published var isKeyboardShortcutSet = false
    
    init() {
        // Start observing system events that might indicate permission changes
        setupNotificationObservers()
        
        // Initial permission checks
        checkAllPermissions()
    }
    
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    private func setupNotificationObservers() {
        // Only observe when app becomes active, as this is a likely time for permissions to have changed
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applicationDidBecomeActive),
            name: NSApplication.didBecomeActiveNotification,
            object: nil
        )
    }
    
    @objc private func applicationDidBecomeActive() {
        checkAllPermissions()
    }
    
    func checkAllPermissions() {
        checkAccessibilityPermissions()
        checkScreenRecordingPermission()
        checkAudioPermissionStatus()
        checkKeyboardShortcut()
    }
    
    func checkAccessibilityPermissions() {
        let options: NSDictionary = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: false]
        let accessibilityEnabled = AXIsProcessTrustedWithOptions(options)
        DispatchQueue.main.async {
            self.isAccessibilityEnabled = accessibilityEnabled
        }
    }
    
    /// Asks macOS first: only then is the app in the list that System Settings shows.
    static func requestAccessibilityPermission() {
        let options: NSDictionary = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        guard !AXIsProcessTrustedWithOptions(options) else { return }
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
    
    func checkScreenRecordingPermission() {
        DispatchQueue.main.async {
            self.isScreenRecordingEnabled = CGPreflightScreenCaptureAccess()
        }
    }
    
    func requestScreenRecordingPermission() {
        CGRequestScreenCaptureAccess()
    }
    
    func checkAudioPermissionStatus() {
        DispatchQueue.main.async {
            self.audioPermissionStatus = AVCaptureDevice.authorizationStatus(for: .audio)
        }
    }
    
    func requestAudioPermission() {
        AVCaptureDevice.requestAccess(for: .audio) { granted in
            DispatchQueue.main.async {
                self.audioPermissionStatus = granted ? .authorized : .denied
            }
        }
    }
    
    func checkKeyboardShortcut() {
        DispatchQueue.main.async {
            self.isKeyboardShortcutSet = KeyboardShortcuts.getShortcut(for: .toggleMiniRecorder) != nil
        }
    }
}

struct PermissionCard: View {
    let icon: InkIcon
    let title: String
    let description: String
    let isGranted: Bool
    let buttonTitle: String
    let buttonAction: () -> Void
    let checkPermission: () -> Void
    var info: InkInfo?
    
    var body: some View {
        VStack(spacing: 0) {
            InkRule.row
            HStack(alignment: .top, spacing: 18) {
                InkSymbol(icon, size: 28)
                    .foregroundStyle(isGranted ? Ink.onGreen : Ink.ink)
                    .frame(width: 56, height: 56)
                    .background(isGranted ? Ink.green : .clear)
                    .overlay { if !isGranted { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) } }
                    .accessibilityHidden(true)
                
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 7) {
                        Text(title).ink(20, .heavy, tracking: -0.035, line: 24)
                            .accessibilityAddTraits(.isHeader)
                        if let info { InkInfoButton(info: info, size: 17) }
                    }
                    Text(description).inkNote(15)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 3)
                    if !isGranted {
                        InkButton(buttonTitle, icon: .right, size: .medium, action: buttonAction)
                            .padding(.top, 12)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                
                // Status indicator with refresh
                HStack(spacing: 14) {
                    HStack(spacing: 8) {
                        InkSymbol(isGranted ? .tick : .cross, size: 16, weight: 2.8)
                        Text(isGranted ? "Granted" : "Not granted").ink(15, .bold, line: 21)
                    }
                    .padding(.vertical, 3)
                    .padding(.leading, isGranted ? 0 : 6)
                    .padding(.trailing, isGranted ? 0 : 8)
                    .foregroundStyle(isGranted ? Ink.ink : Ink.onPink)
                    .background(isGranted ? .clear : Ink.pink)
                    .accessibilityElement(children: .combine)
                    
                    InkButton(icon: .redo, name: "Check again", size: .small, action: checkPermission)
                }
                .frame(height: 32)
            }
            .padding(.vertical, 22)
        }
    }
}

struct PermissionsView: View {
    @EnvironmentObject private var hotkeyManager: HotkeyManager
    @StateObject private var permissionManager = PermissionManager()
    
    var body: some View {
        InkPage {
            InkHeader("Permissions", subtitle: "Mindmic requires the following permissions to function properly", art: .eye)
        } content: {
            // Permission Cards
            InkRows {
                // Keyboard Shortcut Permission
                PermissionCard(
                    icon: .keys,
                    title: "Keyboard Shortcut",
                    description: "Set up a keyboard shortcut to use Mindmic anywhere",
                    isGranted: hotkeyManager.selectedHotkey1 != .none,
                    buttonTitle: "Configure Shortcut",
                    buttonAction: {
                        NotificationCenter.default.post(
                            name: .navigateToDestination,
                            object: nil,
                            userInfo: ["destination": "Settings"]
                        )
                    },
                    checkPermission: { permissionManager.checkKeyboardShortcut() }
                )
                
                // Audio Permission
                PermissionCard(
                    icon: .mic,
                    title: "Microphone Access",
                    description: "Allow Mindmic to record your voice for transcription",
                    isGranted: permissionManager.audioPermissionStatus == .authorized,
                    buttonTitle: permissionManager.audioPermissionStatus == .notDetermined ? "Request Permission" : "Open System Settings",
                    buttonAction: {
                        if permissionManager.audioPermissionStatus == .notDetermined {
                            permissionManager.requestAudioPermission()
                        } else {
                            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") {
                                NSWorkspace.shared.open(url)
                            }
                        }
                    },
                    checkPermission: { permissionManager.checkAudioPermissionStatus() }
                )
                
                // Accessibility Permission
                PermissionCard(
                    icon: .cursor,
                    title: "Accessibility Access",
                    description: "Allow Mindmic to paste transcribed text directly at your cursor position",
                    isGranted: permissionManager.isAccessibilityEnabled,
                    buttonTitle: "Open System Settings",
                    buttonAction: { PermissionManager.requestAccessibilityPermission() },
                    checkPermission: { permissionManager.checkAccessibilityPermissions() },
                    info: InkInfo(
                        title: "Accessibility Access",
                        message: "Mindmic uses Accessibility permissions to paste the transcribed text directly into other applications at your cursor's position. This allows for a seamless dictation experience across your Mac."
                    )
                )
                
                // Screen Recording Permission
                PermissionCard(
                    icon: .screen,
                    title: "Screen Recording Access",
                    description: "Allow Mindmic to understand context from your screen for transcript Enhancement",
                    isGranted: permissionManager.isScreenRecordingEnabled,
                    buttonTitle: "Request Permission",
                    buttonAction: {
                        permissionManager.requestScreenRecordingPermission()
                        // After requesting, open system preferences as fallback
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                            NSWorkspace.shared.open(url)
                        }
                    },
                    checkPermission: { permissionManager.checkScreenRecordingPermission() },
                    info: InkInfo(
                        title: "Screen Recording Access",
                        message: "Mindmic captures on-screen text to understand the context of your voice input, which significantly improves transcription accuracy. It only does this while Context Awareness is turned on in Enhancement. The text is read on your Mac and then becomes part of the request to your AI provider, which you can see in History."
                    )
                )
            }
            .padding(.horizontal, 36)
            .padding(.top, 8)
        }
        .onAppear {
            permissionManager.checkAllPermissions()
        }
    }
}

#Preview {
    PermissionsView()
} 
