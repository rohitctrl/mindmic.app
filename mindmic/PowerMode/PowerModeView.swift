import SwiftUI

extension View {
    func placeholder<Content: View>(
        when shouldShow: Bool,
        alignment: Alignment = .center,
        @ViewBuilder placeholder: () -> Content) -> some View {

        ZStack(alignment: alignment) {
            placeholder().opacity(shouldShow ? 1 : 0)
            self
        }
    }
}

enum ConfigurationMode: Hashable {
    case add
    case edit(PowerModeConfig)
    
    var isAdding: Bool {
        if case .add = self { return true }
        return false
    }
    
    var title: String {
        switch self {
        case .add: return "Add Power Mode"
        case .edit: return "Edit Power Mode"
        }
    }
    
    func hash(into hasher: inout Hasher) {
        switch self {
        case .add:
            hasher.combine(0)
        case .edit(let config):
            hasher.combine(1)
            hasher.combine(config.id)
        }
    }
    
    static func == (lhs: ConfigurationMode, rhs: ConfigurationMode) -> Bool {
        switch (lhs, rhs) {
        case (.add, .add):
            return true
        case (.edit(let lhsConfig), .edit(let rhsConfig)):
            return lhsConfig.id == rhsConfig.id
        default:
            return false
        }
    }
}

enum ConfigurationType {
    case application
    case website
}

let commonEmojis = ["🏢", "🏠", "💼", "🎮", "📱", "📺", "🎵", "📚", "✏️", "🎨", "🧠", "⚙️", "💻", "🌐", "📝", "📊", "🔍", "💬", "📈", "🔧"]

struct PowerModeView: View {
    @StateObject private var powerModeManager = PowerModeManager.shared
    @State private var configurationMode: ConfigurationMode?
    @State private var isReorderMode = false
    
    var body: some View {
        ZStack {
            // Stays underneath while a mode is edited, so the list is still where it was afterwards.
            overview
                .disabled(configurationMode != nil)
                .accessibilityHidden(configurationMode != nil)
            if let configurationMode {
                ConfigurationView(mode: configurationMode, powerModeManager: powerModeManager) {
                    self.configurationMode = nil
                }
            }
        }
    }
    
    private var overview: some View {
        let configurations = powerModeManager.configurations
        return InkPage(width: .infinity) {
            InkHeader("Power Modes", subtitle: "Automate your workflows with context-aware configurations.", art: .bolt)
        } content: {
            HStack(spacing: 14) {
                InkButton("Add Power Mode", icon: .plus) {
                    isReorderMode = false
                    configurationMode = .add
                }
                InkInfoButton(info: InkInfo(
                    title: "What is Power Mode?",
                    message: "Automatically apply custom configurations based on the app/website you are using"
                ), size: 18)
                Spacer(minLength: 0)
                if !configurations.isEmpty {
                    InkButton(isReorderMode ? "Done" : "Reorder", icon: isReorderMode ? .tick : .sort, kind: .outlined) {
                        isReorderMode.toggle()
                    }
                }
            }
            .inkBand(vertical: 18)
            InkRule(2)
            
            if configurations.isEmpty {
                PowerModeEmptyView()
                    .inkBand(vertical: 24)
            } else if isReorderMode {
                InkReorderList(items: configurations, move: powerModeManager.moveConfigurations) { config in
                    PowerModeEmoji(config.emoji, size: 44)
                    Text(config.name)
                        .ink(20, .heavy, tracking: -0.035, line: 24)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if config.isDefault { InkTag("Default", .solid) }
                    if !config.isEnabled { InkTag("Disabled", .outline) }
                }
                .inkBand(vertical: 8)
            } else {
                PowerModeList(powerModeManager: powerModeManager) { config in
                    configurationMode = .edit(config)
                }
                .inkBand(vertical: 0)
                .padding(.bottom, 24)
            }
        }
    }
}
