import SwiftUI
import SwiftData

enum ContentTab: String, CaseIterable {
    case original = "Original"
    case enhanced = "Enhanced"
    case aiRequest = "AI Request"
}

struct TranscriptionCard: View {
    let transcription: Transcription
    let isExpanded: Bool
    let isSelected: Bool
    let onDelete: () -> Void
    let onToggleSelection: () -> Void
    let onToggleExpansion: () -> Void

    @State private var selectedTab: ContentTab = .original

    private var availableTabs: [ContentTab] {
        var tabs = [ContentTab.original]
        if transcription.enhancedText != nil {
            tabs.append(.enhanced)
        }
        if transcription.aiRequestSystemMessage != nil || transcription.aiRequestUserMessage != nil {
            tabs.append(.aiRequest)
        }
        return tabs
    }

    private var hasAudioFile: Bool {
        if let urlString = transcription.audioFileURL,
           let url = URL(string: urlString),
           FileManager.default.fileExists(atPath: url.path) {
            return true
        }
        return false
    }

    private var copyTextForCurrentTab: String {
        switch selectedTab {
        case .original:
            return transcription.text
        case .enhanced:
            return transcription.enhancedText ?? transcription.text
        case .aiRequest:
            var result = ""
            if let systemMsg = transcription.aiRequestSystemMessage, !systemMsg.isEmpty {
                result += systemMsg
            }
            if let userMsg = transcription.aiRequestUserMessage, !userMsg.isEmpty {
                if !result.isEmpty {
                    result += "\n\n"
                }
                result += userMsg
            }
            return result.isEmpty ? transcription.text : result
        }
    }

    private func contentView(_ text: String) -> some View {
        Text(text)
            .ink(17, line: 24)
            .textSelection(.enabled)
    }

    private var aiRequestContentView: some View {
        VStack(alignment: .leading, spacing: 14) {

            if let systemMsg = transcription.aiRequestSystemMessage, !systemMsg.isEmpty {
                requestPart("System Prompt", systemMsg)
            }

            if let userMsg = transcription.aiRequestUserMessage, !userMsg.isEmpty {
                requestPart("User Message", userMsg)
            }
        }
    }

    private func requestPart(_ title: String, _ message: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            InkRule.row
            Text(title).inkCaption().padding(.top, 12)
            Text(message)
                .ink(15, line: 22)
                .textSelection(.enabled)
                .padding(.top, 3)
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Toggle(isOn: Binding(
                get: { isSelected },
                set: { _ in onToggleSelection() }
            )) { EmptyView() }
            .toggleStyle(.inkCheckbox)
            .accessibilityLabel("Select")
            .padding(.top, 1)
            
            VStack(alignment: .leading, spacing: 0) {
                // A button, so that the keyboard and VoiceOver can open and close it too
                Button(action: onToggleExpansion) {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack {
                            Text(transcription.timestamp, format: .dateTime.month(.abbreviated).day().year().hour().minute())
                                .ink(15, .bold, tracking: -0.01, line: 22)
                            Spacer()

                            Text(formatTiming(transcription.duration))
                                .ink(15, .semibold, tracking: -0.01, line: 22)
                                .inkSoft()
                        }

                        if !isExpanded {
                            Text(transcription.text)
                                .inkBody()
                                .multilineTextAlignment(.leading)
                                .lineLimit(2)
                                .padding(.top, 3)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(InkBareStyle())
                .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")

                if isExpanded {
                    expandedContent
                }
            }
        }
        .foregroundStyle(Ink.ink)
        .padding(.horizontal, 18)
        .padding(.top, isExpanded ? 18 : 16)
        .padding(.bottom, isExpanded ? 20 : 15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isExpanded ? Ink.paper : .clear)
        .overlay(alignment: .top) {
            if isExpanded {
                Rectangle().strokeBorder(Ink.ink, lineWidth: 2)
            } else {
                InkRule.row.padding(.horizontal, 18)
            }
        }
        .contentShape(Rectangle())
        .padding(.horizontal, 18)
        // The frame of an open entry takes the place of the next entry's line.
        .padding(.bottom, isExpanded ? -1 : 0)
        .zIndex(isExpanded ? 1 : 0)
        .inkContextMenu("Transcription", items: menuItems)
        .accessibilityActions {
            ForEach(menuItems(), id: \.title) { Button($0.title, action: $0.action) }
        }
        .onChange(of: isExpanded) { oldValue, newValue in
            if newValue {
                selectedTab = .original
            }
        }
    }

    private func menuItems() -> [InkMenuItem] {
        var items = [
            InkMenuItem("Copy Original", icon: .copy) { let _ = ClipboardManager.copyToClipboard(transcription.text) },
            InkMenuItem("Delete", icon: .trash, action: onDelete),
        ]
        if let enhancedText = transcription.enhancedText {
            items.insert(InkMenuItem("Copy Enhanced", icon: .copy) { let _ = ClipboardManager.copyToClipboard(enhancedText) }, at: 0)
        }
        return items
    }

    @ViewBuilder
    private var expandedContent: some View {
        HStack(spacing: 12) {
            InkTabs(options: availableTabs.map { ($0, $0.rawValue) }, selection: $selectedTab)
            Spacer(minLength: 0)
            AnimatedCopyButton(textToCopy: copyTextForCurrentTab)
        }
        .padding(.vertical, 12)

        ScrollView {
            Group {
                switch selectedTab {
                case .original:
                    contentView(transcription.text)
                case .enhanced:
                    if let enhancedText = transcription.enhancedText {
                        contentView(enhancedText)
                    }
                case .aiRequest:
                    aiRequestContentView
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .inkScroll()
        .frame(maxHeight: 300)

        if hasAudioFile, let urlString = transcription.audioFileURL,
           let url = URL(string: urlString) {
            AudioPlayerView(url: url)
                .padding(.top, 16)
        }

        if hasMetadata {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 28), GridItem(.flexible())], spacing: 0) {
                metadataRow(label: "Audio Duration", value: formatTiming(transcription.duration))
                if let powerModeValue = powerModeDisplay(
                    name: transcription.powerModeName,
                    emoji: transcription.powerModeEmoji
                ) {
                    metadataRow(label: "Power Mode", value: powerModeValue)
                }
                if let modelName = transcription.transcriptionModelName {
                    metadataRow(label: "Transcription Model", value: modelName)
                }
                if let duration = transcription.transcriptionDuration {
                    metadataRow(label: "Transcription Time", value: formatTiming(duration))
                }
                if let aiModel = transcription.aiEnhancementModelName {
                    metadataRow(label: "Enhancement Model", value: aiModel)
                }
                if let duration = transcription.enhancementDuration {
                    metadataRow(label: "Enhancement Time", value: formatTiming(duration))
                }
                if let promptName = transcription.promptName {
                    metadataRow(label: "Prompt Used", value: promptName)
                }
            }
            .padding(.top, 14)
        }
    }

    private var hasMetadata: Bool {
        transcription.powerModeName != nil ||
        transcription.powerModeEmoji != nil ||
        transcription.transcriptionModelName != nil ||
        transcription.aiEnhancementModelName != nil ||
        transcription.promptName != nil ||
        transcription.transcriptionDuration != nil ||
        transcription.enhancementDuration != nil
    }
    
    private func formatTiming(_ duration: TimeInterval) -> String {
        if duration < 1 {
            return String(format: "%.0fms", duration * 1000)
        }
        if duration < 60 {
            return String(format: "%.1fs", duration)
        }
        let minutes = Int(duration) / 60
        let seconds = duration.truncatingRemainder(dividingBy: 60)
        return String(format: "%dm %.0fs", minutes, seconds)
    }
    
    private func metadataRow(label: String, value: String) -> some View {
        VStack(spacing: 0) {
            InkRule.row
            HStack(spacing: 12) {
                Text(label).ink(14, line: 20).inkSoft()
                Spacer(minLength: 0)
                Text(value)
                    .ink(14, .bold, line: 20)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(value)
            }
            .frame(height: 31)
        }
        .accessibilityElement(children: .combine)
    }

    private func powerModeDisplay(name: String?, emoji: String?) -> String? {
        guard name != nil || emoji != nil else { return nil }

        switch (emoji?.trimmingCharacters(in: .whitespacesAndNewlines), name?.trimmingCharacters(in: .whitespacesAndNewlines)) {
        case let (.some(emojiValue), .some(nameValue)) where !emojiValue.isEmpty && !nameValue.isEmpty:
            return "\(emojiValue) \(nameValue)"
        case let (.some(emojiValue), _) where !emojiValue.isEmpty:
            return emojiValue
        case let (_, .some(nameValue)) where !nameValue.isEmpty:
            return nameValue
        default:
            return nil
        }
    }
}
