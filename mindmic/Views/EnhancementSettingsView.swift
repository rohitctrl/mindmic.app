import SwiftUI
import UniformTypeIdentifiers

struct EnhancementSettingsView: View {
    @EnvironmentObject private var enhancementService: AIEnhancementService
    @State private var isEditingPrompt = false
    @State private var selectedPromptForEdit: CustomPrompt?
    
    var body: some View {
        InkPage(width: .infinity) {
            InkHeader("Enhancement", art: .pen)
        } content: {
            mainSwitch
            InkRule(2)
            contextSection
                .inkBand(vertical: 6)
            InkRule(2)
            APIKeyManagementView()
                .inkBand(vertical: 23)
            InkRule(2)
            promptSection
                .inkBand(vertical: 23)
        }
        .inkSheet(isPresented: $isEditingPrompt) {
            PromptEditorView(mode: .add) { isEditingPrompt = false }
        }
        .inkSheet(item: $selectedPromptForEdit) { prompt in
            PromptEditorView(mode: .edit(prompt)) { selectedPromptForEdit = nil }
        }
    }
    
    /// The whole band turns pink while enhancement is on.
    private var mainSwitch: some View {
        let isOn = enhancementService.isEnhancementEnabled
        return HStack(spacing: 20) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 10) {
                    Text("Enable Enhancement")
                        .ink(28, .heavy, tracking: -0.045, line: 30)
                        .accessibilityAddTraits(.isHeader)
                    InkInfoButton(info: InkInfo(
                        title: "AI Enhancement",
                        message: "AI enhancement lets you pass the transcribed audio through LLMS to post-process using different prompts suitable for different use cases like e-mails, summary, writing, etc."
                    ), size: 18)
                }
                Text("Turn on AI-powered enhancement features").ink(14, line: 19)
            }
            Spacer(minLength: 0)
            Toggle("Enable Enhancement", isOn: $enhancementService.isEnhancementEnabled)
                .toggleStyle(.ink)
        }
        .inkBand(vertical: 22)
        .foregroundStyle(isOn ? Ink.onPink : Ink.ink)
        .inkOnPink(isOn)
        .background(isOn ? Ink.pink : .clear)
    }
    
    private var contextSection: some View {
        InkRows {
            InkRow(
                "Clipboard Context",
                note: "Use text from clipboard to understand the context",
                isOn: $enhancementService.useClipboardContext,
                isEnabled: enhancementService.isEnhancementEnabled
            )
            InkRow(
                "Context Awareness",
                note: "Learn what is on the screen to understand the context",
                isOn: $enhancementService.useScreenCaptureContext,
                isEnabled: enhancementService.isEnhancementEnabled
            )
        }
    }
    
    private var promptSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Enhancement Prompt")
                .inkHeading()
                .accessibilityAddTraits(.isHeader)
            
            // Reorderable prompts grid with drag-and-drop
            ReorderablePromptGrid(
                selectedPromptId: enhancementService.selectedPromptId,
                onPromptSelected: { prompt in
                    enhancementService.setActivePrompt(prompt)
                },
                onEditPrompt: { prompt in
                    selectedPromptForEdit = prompt
                },
                onDeletePrompt: { prompt in
                    enhancementService.deletePrompt(prompt)
                },
                onAddNewPrompt: {
                    isEditingPrompt = true
                }
            )
        }
    }
}

// MARK: - Drag & Drop Reorderable Grid
private struct ReorderablePromptGrid: View {
    @EnvironmentObject private var enhancementService: AIEnhancementService
    
    let selectedPromptId: UUID?
    let onPromptSelected: (CustomPrompt) -> Void
    let onEditPrompt: (CustomPrompt) -> Void
    let onDeletePrompt: (CustomPrompt) -> Void
    let onAddNewPrompt: () -> Void
    
    @State private var draggingItem: CustomPrompt?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if enhancementService.customPrompts.isEmpty {
                Text("No prompts available").inkNote()
            } else {
                let columns = [
                    GridItem(.adaptive(minimum: 150, maximum: 220), spacing: 12)
                ]
                
                LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
                    ForEach(enhancementService.customPrompts) { prompt in
                        PromptTile(
                            prompt: prompt,
                            isSelected: selectedPromptId == prompt.id,
                            onTap: { onPromptSelected(prompt) },
                            onEdit: onEditPrompt,
                            onDelete: onDeletePrompt
                        )
                        .opacity(draggingItem?.id == prompt.id ? 0.3 : 1.0)
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: draggingItem?.id == prompt.id)
                        .onDrag {
                            draggingItem = prompt
                            return NSItemProvider(object: prompt.id.uuidString as NSString)
                        }
                        .onDrop(
                            of: [UTType.text],
                            delegate: PromptDropDelegate(
                                item: prompt,
                                prompts: $enhancementService.customPrompts,
                                draggingItem: $draggingItem
                            )
                        )
                    }
                    
                    AddPromptTile(action: onAddNewPrompt)
                        .help("Add new prompt")
                        .onDrop(
                            of: [UTType.text],
                            delegate: PromptEndDropDelegate(
                                prompts: $enhancementService.customPrompts,
                                draggingItem: $draggingItem
                            )
                        )
                }
                
                HStack(spacing: 8) {
                    InkSymbol(.info, size: 16)
                    Text("Double-click to edit • Right-click for more options").ink(14, line: 19)
                }
                .inkSoft()
            }
        }
    }
}

// MARK: - Drop Delegates
private struct PromptDropDelegate: DropDelegate {
    let item: CustomPrompt
    @Binding var prompts: [CustomPrompt]
    @Binding var draggingItem: CustomPrompt?
    
    func dropEntered(info: DropInfo) {
        guard let draggingItem = draggingItem, draggingItem != item else { return }
        guard let fromIndex = prompts.firstIndex(of: draggingItem),
              let toIndex = prompts.firstIndex(of: item) else { return }
        
        // Move item as you hover for immediate visual update
        if prompts[toIndex].id != draggingItem.id {
            withAnimation(.easeInOut(duration: 0.12)) {
                let from = fromIndex
                let to = toIndex
                prompts.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
            }
        }
    }
    
    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }
    
    func performDrop(info: DropInfo) -> Bool {
        draggingItem = nil
        return true
    }
}

private struct PromptEndDropDelegate: DropDelegate {
    @Binding var prompts: [CustomPrompt]
    @Binding var draggingItem: CustomPrompt?
    
    func validateDrop(info: DropInfo) -> Bool { true }
    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }
    
    func performDrop(info: DropInfo) -> Bool {
        guard let draggingItem = draggingItem,
              let currentIndex = prompts.firstIndex(of: draggingItem) else {
            self.draggingItem = nil
            return false
        }
        
        // Move to end if dropped on the trailing "Add New" tile
        withAnimation(.easeInOut(duration: 0.12)) {
            prompts.move(fromOffsets: IndexSet(integer: currentIndex), toOffset: prompts.endIndex)
        }
        self.draggingItem = nil
        return true
    }
}
