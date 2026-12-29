import SwiftUI

struct PowerModePopover: View {
    @ObservedObject var powerModeManager = PowerModeManager.shared
    @State private var selectedConfig: PowerModeConfig?

    var body: some View {
        let enabledConfigs = powerModeManager.configurations.filter { $0.isEnabled }
        Group {
            if enabledConfigs.isEmpty {
                RecorderMenu(width: 180, rowsHeight: 56) {
                    Text("Select Power Mode")
                } rows: {
                    VStack(spacing: 5) {
                        InkSymbol(.star, size: 16)
                        Text("No Power Modes Available")
                            .ink(12, .semibold, tracking: -0.02, line: 16)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                }
            } else {
                RecorderMenu(width: 180, rowCount: enabledConfigs.count) {
                    Text("Select Power Mode")
                } rows: {
                    ForEach(enabledConfigs) { config in
                        RecorderMenuRow(title: config.name, isSelected: selectedConfig?.id == config.id) {
                            powerModeManager.setActiveConfiguration(config)
                            selectedConfig = config
                            applySelectedConfiguration()
                        } icon: {
                            Text(config.emoji).font(.system(size: 12))
                        }
                    }
                }
            }
        }
        .onAppear {
            selectedConfig = powerModeManager.activeConfiguration
        }
    }

    private func applySelectedConfiguration() {
        Task {
            if let config = selectedConfig {
                await PowerModeSessionManager.shared.beginSession(with: config)
            }
        }
    }
}
