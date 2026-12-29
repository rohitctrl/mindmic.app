import SwiftUI

struct PromptEditorView: View {
    enum Mode {
        case add
        case edit(CustomPrompt)
        
        static func == (lhs: Mode, rhs: Mode) -> Bool {
            switch (lhs, rhs) {
            case (.add, .add):
                return true
            case let (.edit(prompt1), .edit(prompt2)):
                return prompt1.id == prompt2.id
            default:
                return false
            }
        }
    }
    
    let mode: Mode
    let onClose: () -> Void
    @EnvironmentObject private var enhancementService: AIEnhancementService
    @State private var title: String
    @State private var promptText: String
    @State private var selectedIcon: PromptIcon
    @State private var description: String
    @State private var triggerWords: [String]
    @State private var useSystemInstructions: Bool
    
    private var isEditingPredefinedPrompt: Bool {
        if case .edit(let prompt) = mode {
            return prompt.isPredefined
        }
        return false
    }
    
    init(mode: Mode, onClose: @escaping () -> Void) {
        self.mode = mode
        self.onClose = onClose
        switch mode {
        case .add:
            _title = State(initialValue: "")
            _promptText = State(initialValue: "")
            _selectedIcon = State(initialValue: .documentFill)
            _description = State(initialValue: "")
            _triggerWords = State(initialValue: [])
            _useSystemInstructions = State(initialValue: true)
        case .edit(let prompt):
            _title = State(initialValue: prompt.title)
            _promptText = State(initialValue: prompt.promptText)
            _selectedIcon = State(initialValue: prompt.icon)
            _description = State(initialValue: prompt.description ?? "")
            _triggerWords = State(initialValue: prompt.triggerWords)
            _useSystemInstructions = State(initialValue: prompt.useSystemInstructions)
        }
    }
    
    var body: some View {
        if isEditingPredefinedPrompt {
            // Simplified view for predefined prompts - only trigger word editing
            InkSheet("Edit Trigger Words", width: 620, height: 420) { buttons } content: {
                scrolling {
                    Text("Editing: \(title)").inkHeading()
                    Text("You can only customize the trigger words for system prompts.")
                        .inkNote()
                        .padding(.top, 3)
                    divider
                    TriggerWordsEditor(triggerWords: $triggerWords, startsFocused: true)
                }
            }
        } else {
            // Full editing interface for custom prompts
            InkSheet(mode == .add ? "New Prompt" : "Edit Prompt", width: 660, height: 932) { buttons } content: {
                scrolling {
                    HStack(alignment: .top, spacing: 14) {
                        labeled("Title") {
                            InkField("Enter a short, descriptive title", text: $title, startsFocused: mode == .add)
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Icon").inkCaption()
                            iconMenu
                        }
                    }
                    
                    labeled("Description", note: "Add a brief description of what this prompt does") {
                        InkField("Enter a description", text: $description)
                    }
                    .padding(.top, 16)
                    
                    labeled("Prompt Instructions", note: "Define how AI should enhance your transcriptions") {
                        InkEditor(name: "Prompt Instructions", text: $promptText)
                            .frame(height: 172)
                    }
                    .padding(.top, 16)
                    
                    HStack(spacing: 12) {
                        Toggle("Use System Instructions", isOn: $useSystemInstructions)
                            .toggleStyle(.ink)
                        Text("Use System Instructions").inkLabel().accessibilityHidden(true)
                        InkInfoButton(info: InkInfo(
                            title: "System Instructions",
                            message: "If enabled, your instructions are combined with a general-purpose template to improve transcription quality.\n\nDisable for full control over the AI's system prompt (for advanced users)."
                        ))
                        .padding(.leading, -5)
                    }
                    .padding(.top, 14)
                    
                    divider
                    TriggerWordsEditor(triggerWords: $triggerWords)
                    
                    if case .add = mode {
                        divider
                        templates
                    }
                }
            }
        }
    }
    
    @ViewBuilder
    private var buttons: some View {
        InkButton("Cancel", kind: .outlined, size: .medium, action: onClose)
        InkButton("Save", size: .medium) {
            save()
            onClose()
        }
        .disabled(isEditingPredefinedPrompt ? false : (title.isEmpty || promptText.isEmpty))
        .keyboardShortcut(.return, modifiers: .command)
    }
    
    private func scrolling<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) { content() }
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .padding(.bottom, 24)
        }
        .inkScroll()
    }
    
    private var divider: some View {
        InkRule.row.padding(.top, 16).padding(.bottom, 14)
    }
    
    private func labeled<Content: View>(_ label: String, note: String? = nil, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 0) {
                Text(label).inkCaption()
                if let note { Text(note).inkNote() }
            }
            content()
        }
    }
    
    private var iconMenu: some View {
        InkMenuButton(title: "Icon", sections: iconSections) { isOpen in
            InkMenuBox(isOpen: isOpen) { InkSymbol(selectedIcon.ink) }
        }
        .buttonStyle(InkBareStyle())
        .frame(width: 84)
        .help(selectedIcon.title)
        .accessibilityValue(selectedIcon.title)
    }
    
    private func iconSections() -> [InkMenuSection] {
        [
            ("Document & Text", [.documentFill, .textbox, .sealedFill]),
            ("Communication", [.chatFill, .messageFill, .emailFill]),
            ("Professional", [.meetingFill, .presentationFill, .briefcaseFill]),
            ("Technical", [.codeFill, .terminalFill, .gearFill]),
            ("Content", [.blogFill, .notesFill, .bookFill, .bookmarkFill, .pencilFill]),
            ("Media & Creative", [.videoFill, .micFill, .musicFill, .photoFill, .brushFill]),
        ].map { (title: String, icons: [PromptIcon]) in
            InkMenuSection(title, icons.map { icon in
                InkMenuItem(icon.title, icon: icon.ink, isOn: icon == selectedIcon) { selectedIcon = icon }
            })
        }
    }
    
    private var templates: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Start with a Predefined Template").inkCaption()
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                ForEach(PromptTemplates.all) { template in
                    TemplateButton(prompt: template) {
                        title = template.title
                        promptText = template.promptText
                        selectedIcon = template.icon
                        description = template.description
                    }
                }
            }
        }
    }
    
    private func save() {
        switch mode {
        case .add:
            enhancementService.addPrompt(
                title: title,
                promptText: promptText,
                icon: selectedIcon,
                description: description.isEmpty ? nil : description,
                triggerWords: triggerWords,
                useSystemInstructions: useSystemInstructions
            )
        case .edit(let prompt):
            let updatedPrompt = CustomPrompt(
                id: prompt.id,
                title: prompt.isPredefined ? prompt.title : title,
                promptText: prompt.isPredefined ? prompt.promptText : promptText,
                isActive: prompt.isActive,
                icon: prompt.isPredefined ? prompt.icon : selectedIcon,
                description: prompt.isPredefined ? prompt.description : (description.isEmpty ? nil : description),
                isPredefined: prompt.isPredefined,
                triggerWords: triggerWords,
                useSystemInstructions: useSystemInstructions
            )
            enhancementService.updatePrompt(updatedPrompt)
        }
    }
}

struct TemplateButton: View {
    let prompt: TemplatePrompt
    let action: () -> Void
    @State private var isHovered = false
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                InkSymbol(prompt.icon.ink, size: 22)
                VStack(alignment: .leading, spacing: 1) {
                    Text(prompt.title)
                        .ink(15, .bold, line: 19)
                        .lineLimit(1)
                    Text(prompt.description)
                        .ink(13, line: 17)
                        .inkSoft()
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .frame(height: 76)
            .foregroundStyle(isHovered ? Ink.onPink : Ink.ink)
            .inkOnPink(isHovered)
            .background(isHovered ? Ink.pink : .clear)
            .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
            .contentShape(Rectangle())
        }
        .buttonStyle(InkBareStyle())
        .onHover { isHovered = $0 }
    }
}

// Reusable Trigger Words Editor Component
struct TriggerWordsEditor: View {
    @Binding var triggerWords: [String]
    var startsFocused = false
    var note = "Add multiple words that can activate this prompt"
    @State private var newTriggerWord: String = ""
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Trigger Words").inkCaption()
            Text(note).inkNote().fixedSize(horizontal: false, vertical: true)
            
            // Display existing trigger words as tags
            if !triggerWords.isEmpty {
                InkFlow(spacing: 8) {
                    ForEach(triggerWords, id: \.self) { word in
                        TriggerWordItemView(word: word) {
                            triggerWords.removeAll { $0 == word }
                        }
                    }
                }
                .padding(.top, 8)
            }
            
            // Input for new trigger word
            HStack(spacing: 8) {
                InkField("Add trigger word", text: $newTriggerWord, startsFocused: startsFocused, onSubmit: addTriggerWord)
                InkButton("Add", icon: .plus, kind: .outlined, size: .medium, height: 40, action: addTriggerWord)
                    .disabled(newTriggerWord.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.top, 10)
        }
    }
    
    private func addTriggerWord() {
        let trimmedWord = newTriggerWord.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedWord.isEmpty else { return }
        
        // Check for duplicates (case insensitive)
        let lowerCaseWord = trimmedWord.lowercased()
        guard !triggerWords.contains(where: { $0.lowercased() == lowerCaseWord }) else { return }
        
        triggerWords.append(trimmedWord)
        newTriggerWord = ""
    }
}

struct TriggerWordItemView: View {
    let word: String
    let onDelete: () -> Void
    
    var body: some View {
        HStack(spacing: 2) {
            Text(word)
                .ink(15, .semibold, line: 20)
                .lineLimit(1)
            Button(action: onDelete) {
                InkSymbol(.cross, size: 13, weight: 2.4)
                    .padding(6)
                    .contentShape(Rectangle())
            }
            .buttonStyle(InkBareStyle())
            .help("Remove word")
            .accessibilityLabel("Remove \(word)")
        }
        .padding(.leading, 13)
        .padding(.trailing, 4)
        .frame(height: 34)
        .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
    }
}
