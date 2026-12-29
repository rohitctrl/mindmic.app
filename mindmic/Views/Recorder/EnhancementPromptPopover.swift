import SwiftUI

// Enhancement prompt menu for recorder views
struct EnhancementPromptPopover: View {
    @EnvironmentObject var enhancementService: AIEnhancementService
    @State private var selectedPrompt: CustomPrompt?

    var body: some View {
        RecorderMenu(width: 200, rowCount: enhancementService.allPrompts.count) {
            Toggle("Enhancement Prompt", isOn: $enhancementService.isEnhancementEnabled)
                .toggleStyle(RecorderSwitchStyle())
        } rows: {
            ForEach(enhancementService.allPrompts) { prompt in
                RecorderMenuRow(
                    title: prompt.title,
                    isSelected: selectedPrompt?.id == prompt.id,
                    isOff: !enhancementService.isEnhancementEnabled
                ) {
                    // If enhancement is disabled, enable it first
                    if !enhancementService.isEnhancementEnabled {
                        enhancementService.isEnhancementEnabled = true
                    }
                    enhancementService.setActivePrompt(prompt)
                    selectedPrompt = prompt
                } icon: {
                    InkSymbol(prompt.icon.ink, size: 13)
                }
            }
        }
        .onAppear {
            // Set the initially selected prompt
            selectedPrompt = enhancementService.activePrompt
        }
        .onChange(of: enhancementService.selectedPromptId) { oldValue, newValue in
            selectedPrompt = enhancementService.activePrompt
        }
    }
}
