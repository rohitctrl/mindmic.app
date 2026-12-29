import SwiftUI

/// The emoji of a power mode in a box. The box is pink while the mode is on.
struct PowerModeEmoji: View {
    let emoji: String
    let size: CGFloat
    var isOn = false
    
    init(_ emoji: String, size: CGFloat = 56, isOn: Bool = false) {
        self.emoji = emoji
        self.size = size
        self.isOn = isOn
    }
    
    var body: some View {
        Text(emoji)
            .font(.system(size: size * 0.48))
            .frame(width: size, height: size)
            .background(isOn ? Ink.pink : .clear)
            .overlay { Rectangle().strokeBorder(lineWidth: 2) }
    }
}

struct PowerModeEmptyView: View {
    var body: some View {
        InkEmpty(
            "No Power", "Modes Yet",
            message: "Create first power mode to automate your Mindmic workflow based on apps/website you are using",
            size: 60,
            height: 448,
            glow: .glow(fromRight: 74, fromBottom: 90, reach: 290)
        )
        .overlay(alignment: .bottomTrailing) {
            SVGPath.path("M170 0L10 176H112L70 310L246 122H142Z")
                .fill(Ink.ink)
                .frame(width: 250, height: 310)
                .padding(.trailing, 44)
                .padding(.bottom, 16)
                .accessibilityHidden(true)
        }
    }
}

/// All power modes below each other, with what each one does.
struct PowerModeList: View {
    @ObservedObject var powerModeManager: PowerModeManager
    let onEditConfig: (PowerModeConfig) -> Void
    @EnvironmentObject private var enhancementService: AIEnhancementService
    @EnvironmentObject private var whisperState: WhisperState
    
    private let maxAppIconsToShow = 5
    
    var body: some View {
        InkRows {
            ForEach(powerModeManager.configurations) { config in
                InkRule.row
                row(config)
            }
        }
    }
    
    private func row(_ config: PowerModeConfig) -> some View {
        HStack(alignment: .top, spacing: 16) {
            PowerModeEmoji(config.emoji, isOn: config.isEnabled)
                .foregroundStyle(Ink.ink)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 9) {
                    Text(config.name)
                        .ink(22, .heavy, tracking: -0.04, line: 26)
                        .lineLimit(2)
                    if config.isDefault { InkTag("Default", .solid) }
                }
                triggers(config)
                InkFlow(spacing: 6) {
                    ForEach(Array(chips(config).enumerated()), id: \.offset) { _, chip in
                        HStack(spacing: 6) {
                            InkSymbol(chip.icon, size: 15)
                            Text(chip.text)
                                .ink(14, .semibold, line: 18)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 9)
                        .frame(height: 28)
                        .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 1.5) }
                    }
                }
                .padding(.top, 11)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Toggle(config.name, isOn: Binding(
                get: { config.isEnabled },
                set: { $0 ? powerModeManager.enableConfiguration(with: config.id) : powerModeManager.disableConfiguration(with: config.id) }
            ))
            .toggleStyle(.ink)
        }
        .padding(.vertical, 18)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { onEditConfig(config) }
        .inkContextMenu(config.name) {
            [
                InkMenuItem("Edit", icon: .pencil) { onEditConfig(config) },
                InkMenuItem("Remove", icon: .trash) { powerModeManager.removeConfiguration(with: config.id) },
            ]
        }
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Edit") { onEditConfig(config) }
        .accessibilityAction(named: "Remove") { powerModeManager.removeConfiguration(with: config.id) }
    }
    
    @ViewBuilder
    private func triggers(_ config: PowerModeConfig) -> some View {
        let apps = config.appConfigs ?? [], websites = config.urlConfigs?.count ?? 0
        if !apps.isEmpty || websites > 0 {
            HStack(spacing: 14) {
                if !apps.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(apps.prefix(maxAppIconsToShow)) { app in
                            PowerModeAppIcon(bundleId: app.bundleIdentifier).help(app.appName)
                        }
                        Text(apps.count == 1 ? "1 App" : "\(apps.count) Apps")
                    }
                }
                if websites > 0 {
                    HStack(spacing: 6) {
                        InkSymbol(.globe, size: 17)
                        Text(websites == 1 ? "1 Website" : "\(websites) Websites")
                    }
                }
            }
            .ink(14, .semibold, line: 20)
            .foregroundStyle(Ink.soft)
            .padding(.top, 2)
        }
    }
    
    /// What the mode sets, in the order it is applied. Whatever stays at its default is left out.
    private func chips(_ config: PowerModeConfig) -> [(icon: InkIcon, text: String)] {
        var chips: [(icon: InkIcon, text: String)] = []
        let model = whisperState.allAvailableModels.first { $0.name == config.selectedTranscriptionModelName }
        if let model { chips.append((.wave, model.displayName)) }
        if let language = config.selectedLanguage {
            let name = language == "auto" ? "Auto" : language == "en" ? "English" : model?.supportedLanguages[language] ?? language.uppercased()
            chips.append((.globe, name))
        }
        if config.isAIEnhancementEnabled, let modelName = config.selectedAIModel, !modelName.isEmpty { chips.append((.layers, modelName)) }
        if config.isAutoSendEnabled { chips.append((.keys, "Auto Send")) }
        if config.isAIEnhancementEnabled {
            if config.useScreenCapture { chips.append((.screen, "Context Awareness")) }
            let prompt = enhancementService.allPrompts.first { $0.id.uuidString == config.selectedPrompt }
            chips.append((.star, prompt?.title ?? "AI"))
        }
        return chips
    }
}

struct PowerModeAppIcon: View {
    let bundleId: String
    var size: CGFloat = 20
    
    var body: some View {
        if let appUrl = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: appUrl.path))
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
        } else {
            InkSymbol(.screen, size: size)
        }
    }
}
