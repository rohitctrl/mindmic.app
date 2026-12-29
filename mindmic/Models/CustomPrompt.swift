import Foundation
import SwiftUI

enum PromptIcon: String, Codable, CaseIterable {
    // Document & Text
    case documentFill = "doc.text.fill"
    case textbox = "textbox"
    case sealedFill = "checkmark.seal.fill"
    
    // Communication
    case chatFill = "bubble.left.and.bubble.right.fill"
    case messageFill = "message.fill"
    case emailFill = "envelope.fill"
    
    // Professional
    case meetingFill = "person.2.fill"
    case presentationFill = "person.wave.2.fill"
    case briefcaseFill = "briefcase.fill"
    
    // Technical
    case codeFill = "curlybraces"
    case terminalFill = "terminal.fill"
    case gearFill = "gearshape.fill"
    
    // Content
    case blogFill = "doc.text.image.fill"
    case notesFill = "note"
    case bookFill = "book.fill"
    case bookmarkFill = "bookmark.fill"
    case pencilFill = "pencil.circle.fill"
    
    // Media & Creative
    case videoFill = "video.fill"
    case micFill = "mic.fill"
    case musicFill = "music.note"
    case photoFill = "photo.fill"
    case brushFill = "paintbrush.fill"
    
    var title: String {
        switch self {
        // Document & Text
        case .documentFill: return "Document"
        case .textbox: return "Textbox"
        case .sealedFill: return "Sealed"
            
        // Communication
        case .chatFill: return "Chat"
        case .messageFill: return "Message"
        case .emailFill: return "Email"
            
        // Professional
        case .meetingFill: return "Meeting"
        case .presentationFill: return "Presentation"
        case .briefcaseFill: return "Briefcase"
            
        // Technical
        case .codeFill: return "Code"
        case .terminalFill: return "Terminal"
        case .gearFill: return "Settings"
            
        // Content
        case .blogFill: return "Blog"
        case .notesFill: return "Notes"
        case .bookFill: return "Book"
        case .bookmarkFill: return "Bookmark"
        case .pencilFill: return "Edit"
            
        // Media & Creative
        case .videoFill: return "Video"
        case .micFill: return "Audio"
        case .musicFill: return "Music"
        case .photoFill: return "Photo"
        case .brushFill: return "Design"
        }
    }
}

extension PromptIcon {
    /// The icon drawn in the style of the app.
    var ink: InkIcon {
        switch self {
        case .documentFill: .page
        case .textbox: .textbox
        case .sealedFill: .seal
        case .chatFill: .chat
        case .messageFill: .message
        case .emailFill: .mail
        case .meetingFill: .people
        case .presentationFill: .speaker
        case .briefcaseFill: .briefcase
        case .codeFill: .code
        case .terminalFill: .terminal
        case .gearFill: .sliders
        case .blogFill: .article
        case .notesFill: .clipboard
        case .bookFill: .book
        case .bookmarkFill: .bookmark
        case .pencilFill: .pencil
        case .videoFill: .video
        case .micFill: .mic
        case .musicFill: .music
        case .photoFill: .photo
        case .brushFill: .brush
        }
    }
}

struct CustomPrompt: Identifiable, Codable, Equatable {
    let id: UUID
    let title: String
    let promptText: String
    var isActive: Bool
    let icon: PromptIcon
    let description: String?
    let isPredefined: Bool
    let triggerWords: [String]
    let useSystemInstructions: Bool
    
    init(
        id: UUID = UUID(),
        title: String,
        promptText: String,
        isActive: Bool = false,
        icon: PromptIcon = .documentFill,
        description: String? = nil,
        isPredefined: Bool = false,
        triggerWords: [String] = [],
        useSystemInstructions: Bool = true
    ) {
        self.id = id
        self.title = title
        self.promptText = promptText
        self.isActive = isActive
        self.icon = icon
        self.description = description
        self.isPredefined = isPredefined
        self.triggerWords = triggerWords
        self.useSystemInstructions = useSystemInstructions
    }

    enum CodingKeys: String, CodingKey {
        case id, title, promptText, isActive, icon, description, isPredefined, triggerWords, useSystemInstructions
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        promptText = try container.decode(String.self, forKey: .promptText)
        isActive = try container.decode(Bool.self, forKey: .isActive)
        icon = try container.decode(PromptIcon.self, forKey: .icon)
        description = try container.decodeIfPresent(String.self, forKey: .description)
        isPredefined = try container.decode(Bool.self, forKey: .isPredefined)
        triggerWords = try container.decode([String].self, forKey: .triggerWords)
        useSystemInstructions = try container.decodeIfPresent(Bool.self, forKey: .useSystemInstructions) ?? true
    }
    
    var finalPromptText: String {
        if useSystemInstructions {
            return String(format: AIPrompts.customPromptTemplate, self.promptText)
        } else {
            return self.promptText
        }
    }
}

// MARK: - Tiles

/// One prompt to choose. A click selects it, a double click opens it.
struct PromptTile: View {
    let prompt: CustomPrompt
    let isSelected: Bool
    let onTap: () -> Void
    let onEdit: (CustomPrompt) -> Void
    let onDelete: (CustomPrompt) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            InkSymbol(prompt.icon.ink, size: 26)
            Spacer(minLength: 0)
            Text(prompt.title)
                .ink(16, .bold, tracking: -0.015, line: 19)
                .lineLimit(2)
            if let trigger = prompt.triggerWords.first {
                HStack(spacing: 4) {
                    InkSymbol(.mic, size: 13)
                    Text(trigger).lineLimit(1)
                    if prompt.triggerWords.count > 1 {
                        Text("+\(prompt.triggerWords.count - 1)").fixedSize()
                    }
                }
                .ink(13, .semibold, line: 17)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 112)
        .foregroundStyle(isSelected ? Ink.onPink : Ink.ink)
        .background(isSelected ? Ink.pink : .clear)
        .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            // Double tap to edit
            onEdit(prompt)
        }
        .onTapGesture(count: 1) {
            // Single tap to select
            onTap()
        }
        .inkContextMenu(prompt.title) {
            let edit = InkMenuItem("Edit", icon: .pencil) { onEdit(prompt) }
            return prompt.isPredefined ? [edit] : [edit, InkMenuItem("Delete", icon: .trash) { onDelete(prompt) }]
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { onTap() }
        .accessibilityAction(named: "Edit") { onEdit(prompt) }
        .accessibilityActions {
            if !prompt.isPredefined { Button("Delete") { onDelete(prompt) } }
        }
    }
}

/// The dashed tile at the end of the prompts.
struct AddPromptTile: View {
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            InkSymbol(.plus, size: 30, weight: 2.4)
                .frame(maxWidth: .infinity)
                .frame(height: 112)
                .foregroundStyle(isHovered ? Ink.onPink : Ink.ink)
                .background(isHovered ? Ink.pink : .clear)
                .overlay { Rectangle().inset(by: 1).stroke(Ink.ink, style: StrokeStyle(lineWidth: 2, dash: [5, 4])) }
                .contentShape(Rectangle())
        }
        .buttonStyle(InkBareStyle())
        .onHover { isHovered = $0 }
        .accessibilityLabel("Add New")
    }
}
