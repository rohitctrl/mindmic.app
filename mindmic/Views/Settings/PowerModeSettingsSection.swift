import SwiftUI

struct PowerModeSettingsSection: View {
    @ObservedObject private var powerModeManager = PowerModeManager.shared
    @AppStorage("powerModeUIFlag") private var powerModeUIFlag = false
    @State private var showDisableAlert = false
    
    var body: some View {
        InkGroup("Power Mode") {
            InkRow(
                "Enable Power Mode",
                note: "Enable to automatically apply custom configurations based on the app or website you are using.",
                isOn: toggleBinding
            )
        }
        .inkAlert(
            "Power Mode Still Active",
            message: "Power Mode can't be disabled while any configuration is still enabled. Disable or remove your Power Modes first.",
            isPresented: $showDisableAlert,
            actions: [InkAlertAction("Got it")]
        )
    }
    
    private var toggleBinding: Binding<Bool> {
        Binding(
            get: { powerModeUIFlag },
            set: { newValue in
                if newValue {
                    powerModeUIFlag = true
                } else if powerModeManager.configurations.noneEnabled {
                    powerModeUIFlag = false
                } else {
                    showDisableAlert = true
                }
            }
        )
    }
    
}

private extension Array where Element == PowerModeConfig {
    var noneEnabled: Bool {
        allSatisfy { !$0.isEnabled }
    }
}
