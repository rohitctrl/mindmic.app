import SwiftUI

struct AudioInputSettingsView: View {
    @ObservedObject var audioDeviceManager = AudioDeviceManager.shared
    
    var body: some View {
        InkPage {
            InkHeader("Audio Input", subtitle: "Configure your microphone preferences", art: .ear)
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                inputModeSection
                
                if audioDeviceManager.inputMode == .custom {
                    customDeviceSection
                } else if audioDeviceManager.inputMode == .prioritized {
                    prioritizedDevicesSection
                }
            }
            .padding(.horizontal, 36)
            .padding(.top, 26)
            .padding(.bottom, 32)
        }
    }
    
    private var inputModeSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Input Mode").inkHeading().accessibilityAddTraits(.isHeader)
            
            HStack(spacing: 16) {
                ForEach(AudioInputMode.allCases, id: \.self) { mode in
                    InputModeCard(
                        mode: mode,
                        isSelected: audioDeviceManager.inputMode == mode,
                        action: { audioDeviceManager.selectInputMode(mode) }
                    )
                }
            }
        }
    }
    
    @ViewBuilder
    private var customDeviceSection: some View {
        if audioDeviceManager.availableDevices.isEmpty {
            emptyDevicesState
        } else {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Available Devices").inkHeading().accessibilityAddTraits(.isHeader)
                    Spacer()
                    InkButton("Refresh", icon: .redo, kind: .outlined, size: .medium) {
                        audioDeviceManager.loadAvailableDevices()
                    }
                }
                
                Text("Note: Selecting a device here will override your Mac's system-wide default microphone.")
                    .inkNote()
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
                    .padding(.bottom, 14)
                
                InkRows {
                    ForEach(audioDeviceManager.availableDevices, id: \.id) { device in
                        DeviceSelectionCard(
                            name: device.name,
                            isSelected: audioDeviceManager.selectedDeviceID == device.id,
                            isActive: audioDeviceManager.getCurrentDevice() == device.id
                        ) {
                            audioDeviceManager.selectDevice(id: device.id)
                        }
                    }
                }
                // The chosen row is a little wider than the others.
                .padding(.horizontal, -DeviceSelectionCard.overhang)
            }
            .padding(.top, 36)
        }
    }
    
    @ViewBuilder
    private var prioritizedDevicesSection: some View {
        if audioDeviceManager.availableDevices.isEmpty {
            emptyDevicesState
        } else {
            VStack(alignment: .leading, spacing: 0) {
                prioritizedDevicesContent
                availableDevicesContent
            }
            .padding(.top, 34)
        }
    }
    
    private var prioritizedDevicesContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Prioritized Devices").inkHeading().accessibilityAddTraits(.isHeader)
            Text("Devices will be used in order of priority. If a device is unavailable, the next one will be tried. If no prioritized device is available, the system default microphone will be used.")
                .inkNote()
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 5)
            Text("Warning: Using a prioritized device will override your Mac's system-wide default microphone if it becomes active.")
                .ink(14, .semibold, line: 19.6)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
                .padding(.bottom, 12)
            
            if audioDeviceManager.prioritizedDevices.isEmpty {
                Text("No prioritized devices")
                    .inkNote()
                    .padding(.vertical, 8)
            } else {
                prioritizedDevicesList
            }
        }
    }
    
    private var availableDevicesContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Available Devices").inkHeading().accessibilityAddTraits(.isHeader)
            availableDevicesList
        }
        .padding(.top, 26)
    }
    
    private var emptyDevicesState: some View {
        InkEmpty("No Audio", "Devices", size: 44, height: 272, glow: .glow(fromRight: 104, fromBottom: 58, reach: 250, spacing: 12)) {
            Text("Connect an audio input device to get started")
                .ink(16, line: 22)
                .frame(width: 210, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 36)
    }
    
    private var prioritizedDevicesList: some View {
        InkRows {
            ForEach(audioDeviceManager.prioritizedDevices.sorted(by: { $0.priority < $1.priority })) { device in
                devicePriorityCard(for: device)
            }
        }
    }
    
    private func devicePriorityCard(for prioritizedDevice: PrioritizedDevice) -> some View {
        let device = audioDeviceManager.availableDevices.first(where: { $0.uid == prioritizedDevice.id })
        return DevicePriorityCard(
            name: prioritizedDevice.name,
            priority: prioritizedDevice.priority,
            isActive: device.map { audioDeviceManager.getCurrentDevice() == $0.id } ?? false,
            isPrioritized: true,
            isAvailable: device != nil,
            canMoveUp: prioritizedDevice.priority > 0,
            canMoveDown: prioritizedDevice.priority < audioDeviceManager.prioritizedDevices.count - 1,
            onTogglePriority: { audioDeviceManager.removePrioritizedDevice(id: prioritizedDevice.id) },
            onMoveUp: { moveDeviceUp(prioritizedDevice) },
            onMoveDown: { moveDeviceDown(prioritizedDevice) }
        )
    }
    
    private var availableDevicesList: some View {
        let unprioritizedDevices = audioDeviceManager.availableDevices.filter { device in
            !audioDeviceManager.prioritizedDevices.contains { $0.id == device.uid }
        }
        
        return Group {
            if unprioritizedDevices.isEmpty {
                Text("No additional devices available")
                    .inkNote()
                    .padding(.vertical, 8)
            } else {
                InkRows {
                    ForEach(unprioritizedDevices, id: \.id) { device in
                        DevicePriorityCard(
                            name: device.name,
                            priority: nil,
                            isActive: audioDeviceManager.getCurrentDevice() == device.id,
                            isPrioritized: false,
                            isAvailable: true,
                            canMoveUp: false,
                            canMoveDown: false,
                            onTogglePriority: { audioDeviceManager.addPrioritizedDevice(uid: device.uid, name: device.name) },
                            onMoveUp: {},
                            onMoveDown: {}
                        )
                    }
                }
            }
        }
    }
    
    private func moveDeviceUp(_ device: PrioritizedDevice) {
        guard device.priority > 0,
              let currentIndex = audioDeviceManager.prioritizedDevices.firstIndex(where: { $0.id == device.id })
        else { return }
        
        var devices = audioDeviceManager.prioritizedDevices
        devices.swapAt(currentIndex, currentIndex - 1)
        updatePriorities(devices)
    }
    
    private func moveDeviceDown(_ device: PrioritizedDevice) {
        guard device.priority < audioDeviceManager.prioritizedDevices.count - 1,
              let currentIndex = audioDeviceManager.prioritizedDevices.firstIndex(where: { $0.id == device.id })
        else { return }
        
        var devices = audioDeviceManager.prioritizedDevices
        devices.swapAt(currentIndex, currentIndex + 1)
        updatePriorities(devices)
    }
    
    private func updatePriorities(_ devices: [PrioritizedDevice]) {
        let updatedDevices = devices.enumerated().map { index, device in
            PrioritizedDevice(id: device.id, name: device.name, priority: index)
        }
        audioDeviceManager.updatePriorities(devices: updatedDevices)
    }
}

struct InputModeCard: View {
    let mode: AudioInputMode
    let isSelected: Bool
    let action: () -> Void
    
    private var icon: InkIcon {
        switch mode {
        case .systemDefault: return .mac
        case .custom: return .mic
        case .prioritized: return .list
        }
    }
    
    private var description: String {
        switch mode {
        case .systemDefault: return "Use system's default input device"
        case .custom: return "Select a specific input device"
        case .prioritized: return "Set up device priority order"
        }
    }
    
    var body: some View {
        Button(action: action) {
            InkCard(isOn: isSelected, height: 138) {
                VStack(alignment: .leading, spacing: 0) {
                    InkSymbol(icon, size: 30)
                    Spacer(minLength: 8)
                    Text(mode.rawValue).ink(20, .heavy, tracking: -0.035, line: 24)
                    Text(description).ink(14, line: 18).inkSoft()
                        .lineLimit(2)
                        .padding(.top, 2)
                }
                .padding(18)
            }
        }
        .buttonStyle(InkBareStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

/// Says that a microphone is the one in use.
private struct ActiveLabel: View {
    var body: some View {
        HStack(spacing: 7) {
            InkSymbol(.sound, size: 18)
            Text("Active").ink(14, .bold, line: 18)
        }
    }
}

struct DeviceSelectionCard: View {
    static let overhang: CGFloat = 14
    let name: String
    let isSelected: Bool
    let isActive: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                InkRule.row.padding(.horizontal, Self.overhang)
                HStack(spacing: 14) {
                    InkRadio(isOn: isSelected)
                    Text(name).inkSubheading().lineLimit(1)
                    Spacer(minLength: 12)
                    if isActive { ActiveLabel() }
                }
                .padding(.horizontal, Self.overhang)
                .frame(height: 60)
                .foregroundStyle(isSelected ? Ink.onPink : Ink.ink)
                .background(isSelected ? Ink.pink : .clear)
                .overlay { if isSelected { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) } }
            }
        }
        .buttonStyle(InkBareStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

struct DevicePriorityCard: View {
    let name: String
    let priority: Int?
    let isActive: Bool
    let isPrioritized: Bool
    let isAvailable: Bool
    let canMoveUp: Bool
    let canMoveDown: Bool
    let onTogglePriority: () -> Void
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void
    
    var body: some View {
        VStack(spacing: 0) {
            InkRule.row
            HStack(spacing: 14) {
                if let priority = priority {
                    Text("\(priority + 1)")
                        .ink(30, .heavy, tracking: -0.05)
                        .frame(width: 34, alignment: .leading)
                }
                
                // Device name
                Text(name)
                    .inkSubheading()
                    .foregroundStyle(isAvailable ? Ink.ink : Ink.soft)
                    .lineLimit(1)
                
                Spacer(minLength: 12)
                
                // Active status
                if isActive {
                    ActiveLabel()
                } else if !isAvailable && isPrioritized {
                    HStack(spacing: 7) {
                        InkSymbol(.cross, size: 14, weight: 2.6)
                        Text("Unavailable").ink(14, .bold, line: 18)
                    }
                    .foregroundStyle(Ink.soft)
                }
                
                HStack(spacing: 6) {
                    // Priority controls (only show if prioritized)
                    if isPrioritized {
                        InkButton(icon: .up, name: "Move \(name) up", size: .small, action: onMoveUp)
                            .disabled(!canMoveUp)
                        InkButton(icon: .down, name: "Move \(name) down", size: .small, action: onMoveDown)
                            .disabled(!canMoveDown)
                    }
                    
                    // Toggle priority button
                    InkButton(
                        icon: isPrioritized ? .minus : .plus,
                        name: isPrioritized ? "Remove \(name) from the list" : "Add \(name) to the list",
                        size: .small,
                        action: onTogglePriority
                    )
                }
                .padding(.leading, 6)
            }
            .frame(height: 60)
        }
    }
}
