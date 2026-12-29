import CoreAudio
import KeyboardShortcuts
import SwiftUI

/// Chooses the microphone, once the app may use it.
struct OnboardingMicrophonePicker: View {
    @ObservedObject var devices: AudioDeviceManager

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if devices.availableDevices.isEmpty {
                HStack(spacing: 10) {
                    InkSymbol(.mic, size: 18)
                    Text("No microphones found").inkLabel()
                }
                .accessibilityElement(children: .combine)
            } else {
                InkPicker(title: "Microphone", value: name, selection: selection, width: 340, height: 48, options: devices.availableDevices.map { InkOption($0.id, $0.name) })
                Text("Your Mac's own microphone gives the best results.").inkNote()
            }
        }
        .onAppear(perform: chooseDevice)
        .onChange(of: devices.availableDevices.map(\.id)) { chooseDevice() }
    }

    private var name: String {
        devices.availableDevices.first { $0.id == devices.selectedDeviceID }?.name ?? "Select Device"
    }

    private var selection: Binding<AudioDeviceID?> {
        Binding { devices.selectedDeviceID } set: { id in
            if let id { select(id) }
        }
    }

    private func select(_ id: AudioDeviceID) {
        devices.selectDevice(id: id)
        devices.selectInputMode(.custom)
    }

    static func firstChoice(of devices: [(id: AudioDeviceID, uid: String, name: String)]) -> AudioDeviceID? {
        let builtIn = devices.first { device in
            // Its name differs from Mac to Mac, its ID does not.
            let name = device.name.lowercased()
            return device.uid.hasPrefix("BuiltIn") || name.contains("built-in") || name.contains("internal")
        }
        return (builtIn ?? devices.first)?.id
    }

    /// Starts with the built-in microphone, or with the first one there is.
    private func chooseDevice() {
        guard devices.selectedDeviceID == nil else { return }
        if let id = Self.firstChoice(of: devices.availableDevices) {
            select(id)
        } else {
            devices.selectInputMode(.systemDefault)
        }
    }
}

struct OnboardingAccessNote: View {
    var body: some View {
        HStack(spacing: 10) {
            InkSymbol(.tick, size: 18, weight: 2.6)
                .foregroundStyle(Ink.onGreen)
                .frame(width: 32, height: 32)
                .background(Ink.green)
            Text("Access is on").ink(18, .semibold, line: 25)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Six keys to choose from, and a wide one that records a shortcut of your own.
struct OnboardingShortcutPanel: View {
    @ObservedObject var hotkeyManager: HotkeyManager
    @State private var custom = Self.customShortcut
    @State private var isRecording = false

    /// The recorded shortcut as text, such as "⌥Space". Empty if there is none.
    static var customShortcut: String {
        KeyboardShortcuts.getShortcut(for: .toggleMiniRecorder).map { "\($0)" } ?? ""
    }

    var body: some View {
        Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            GridRow {
                ForEach(Self.keys.prefix(4), id: \.self, content: keyTile)
            }
            GridRow {
                ForEach(Self.keys.dropFirst(4), id: \.self, content: keyTile)
                customTile.gridCellColumns(2)
            }
        }
        .frame(maxWidth: 420)
    }

    private static let keys = HotkeyManager.HotkeyOption.allCases.filter(\.isModifierKey)

    private func keyTile(_ option: HotkeyManager.HotkeyOption) -> some View {
        Button { hotkeyManager.selectedHotkey1 = option } label: {
            KeyTile(name: OnboardingKey.name(for: option.displayName), isOn: hotkeyManager.selectedHotkey1 == option) {
                Text(OnboardingKey.sign(for: option.displayName))
            }
        }
        .buttonStyle(InkBareStyle())
        .accessibilityLabel(OnboardingKey.name(for: option.displayName))
        .accessibilityAddTraits(hotkeyManager.selectedHotkey1 == option ? .isSelected : [])
    }

    private var isCustom: Bool { hotkeyManager.selectedHotkey1 == .custom }

    @ViewBuilder
    private var customTile: some View {
        let tile = KeyTile(name: isRecording ? "Press Shortcut" : "Custom", isOn: isCustom || isRecording) {
            if isRecording || custom.isEmpty {
                InkSymbol(isRecording ? .keys : .plus, size: 18)
            } else {
                Text(custom)
            }
        }
        if custom.isEmpty || isCustom {
            // A click records. The key counts as chosen once there is a shortcut.
            tile
                .accessibilityHidden(true)
                .overlay {
                    InvisibleRecorder(title: "Custom", name: .toggleMiniRecorder) { shortcut in
                        custom = Self.customShortcut
                        if shortcut != nil {
                            hotkeyManager.selectedHotkey1 = .custom
                        } else {
                            hotkeyManager.objectWillChange.send()
                            hotkeyManager.updateShortcutStatus()
                        }
                    } onRecording: { isActive in
                        if isRecording != isActive { isRecording = isActive }
                    }
                }
        } else {
            Button { hotkeyManager.selectedHotkey1 = .custom } label: { tile }
                .buttonStyle(InkBareStyle())
                .accessibilityLabel("Custom, \(custom)")
        }
    }

    private struct KeyTile<Sign: View>: View {
        let name: String
        let isOn: Bool
        @ViewBuilder let sign: Sign
        @State private var isHovered = false

        var body: some View {
            VStack(alignment: .leading, spacing: 0) {
                sign
                    .font(InkFont.font(18, .medium))
                    .frame(height: 20)
                Spacer(minLength: 0)
                Text(name).font(InkFont.font(12)).tracking(-0.2)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.leading, 9)
            .padding(.trailing, 4)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 76)
            .foregroundStyle(isOn || isHovered ? Ink.onPink : Ink.ink)
            .background(isOn ? Ink.pink : isHovered ? Ink.pink.opacity(0.45) : Ink.paper)
            .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
            .onHover { isHovered = $0 }
        }
    }
}
