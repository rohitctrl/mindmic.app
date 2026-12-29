import SwiftUI

struct DictionarySettingsView: View {
    @State private var selectedSection: DictionarySection = .replacements
    let whisperPrompt: WhisperPrompt
    
    enum DictionarySection: String, CaseIterable {
        case replacements = "Word Replacements"
        case spellings = "Correct Spellings"
        
        var description: String {
            switch self {
            case .spellings:
                return "Add words to help Mindmic recognize them properly"
            case .replacements:
                return "Automatically replace specific words/phrases with custom formatted text "
            }
        }
    }
    
    var body: some View {
        InkPage {
            InkHeader("Dictionary", subtitle: "Enhance Mindmic's transcription accuracy by teaching it your vocabulary", art: .letters)
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                sectionSelector
                selectedSectionContent
                    .padding(.top, 26)
            }
            .padding(.horizontal, 36)
            .padding(.top, 24)
            .padding(.bottom, 32)
        }
    }
    
    private var sectionSelector: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Select Section").inkHeading().accessibilityAddTraits(.isHeader)
            
            HStack(spacing: 16) {
                ForEach(DictionarySection.allCases, id: \.self) { section in
                    SectionCard(
                        section: section,
                        isSelected: selectedSection == section,
                        action: { selectedSection = section }
                    )
                }
            }
        }
    }
    
    @ViewBuilder
    private var selectedSectionContent: some View {
        switch selectedSection {
        case .spellings:
            DictionaryView(whisperPrompt: whisperPrompt)
        case .replacements:
            WordReplacementView()
        }
    }
}

struct SectionCard: View {
    let section: DictionarySettingsView.DictionarySection
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            InkCard(isOn: isSelected, height: 104) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(section.rawValue).ink(20, .heavy, tracking: -0.035, line: 24)
                    Text(section.description).ink(14, line: 18).inkSoft()
                        .lineLimit(2)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 16)
            }
        }
        .buttonStyle(InkBareStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}
