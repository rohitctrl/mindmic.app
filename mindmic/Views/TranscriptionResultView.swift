import SwiftUI

enum TranscriptionTab: String, CaseIterable {
    case original = "Original"
    case enhanced = "Enhanced"
}

struct TranscriptionResultView: View {
    let transcription: Transcription
    
    @State private var selectedTab: TranscriptionTab = .original
    
    private var availableTabs: [TranscriptionTab] {
        var tabs: [TranscriptionTab] = [.original]
        if transcription.enhancedText != nil {
            tabs.append(.enhanced)
        }
        return tabs
    }
    
    private var textForSelectedTab: String {
        switch selectedTab {
        case .original:
            return transcription.text
        case .enhanced:
            return transcription.enhancedText ?? ""
        }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Transcription Result")
                .ink(30, .heavy, tracking: -0.045, line: 32)
                .accessibilityAddTraits(.isHeader)
            
            HStack(spacing: 8) {
                if availableTabs.count > 1 {
                    InkTabs(options: availableTabs.map { ($0, $0.rawValue) }, selection: $selectedTab)
                }
                Spacer()
                AnimatedCopyButton(textToCopy: textForSelectedTab)
                AnimatedSaveButton(textToSave: textForSelectedTab)
            }
            .padding(.top, 16)
            
            Text(textForSelectedTab)
                .ink(18, line: 27)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 18)
            
            Text("Duration: \(formatDuration(transcription.duration))")
                .ink(15, .semibold, line: 21)
                .inkSoft()
                .padding(.top, 22)
        }
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}
