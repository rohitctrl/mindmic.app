import SwiftUI

struct ModelSettingsView: View {
    @ObservedObject var whisperPrompt: WhisperPrompt
    @AppStorage("SelectedLanguage") private var selectedLanguage: String = "en"
    @AppStorage("IsTextFormattingEnabled") private var isTextFormattingEnabled = true
    @AppStorage("IsVADEnabled") private var isVADEnabled = true
    @AppStorage("AppendTrailingSpace") private var appendTrailingSpace = true
    @AppStorage(SentenceFit.settingKey) private var fitsIntoSentence = true
    @AppStorage(FillerWords.isOnKey) private var removesFillerWords = true
    @AppStorage(FillerWords.settingKey) private var fillerWords = FillerWords.standard
    @State private var customPrompt: String = ""
    @State private var isEditing: Bool = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            InkRule.row
            
            HStack(spacing: 8) {
                Text("Output Format").inkHeading().accessibilityAddTraits(.isHeader)
                InkInfoButton(info: InkInfo(
                    title: "Output Format Guide",
                    message: "Unlike GPT, Voice Models(whisper) follows the style of your prompt rather than instructions. Use examples of your desired output format instead of commands.",
                    link: URL(string: "https://cookbook.openai.com/examples/whisper_prompting_guide#comparison-with-gpt-prompting")
                ), size: 17)
                
                Spacer()
                
                InkButton(isEditing ? "Save" : "Edit", icon: isEditing ? .tick : .pencil, kind: isEditing ? .filled : .outlined, size: .medium) {
                    if isEditing {
                        // Save changes
                        whisperPrompt.setCustomPrompt(customPrompt, for: selectedLanguage)
                        isEditing = false
                    } else {
                        // Enter edit mode
                        customPrompt = whisperPrompt.getLanguagePrompt(for: selectedLanguage)
                        isEditing = true
                    }
                }
            }
            .padding(.top, 18)
            
            Group {
                if isEditing {
                    InkEditor(name: "Output Format", text: $customPrompt)
                        .frame(height: 112)
                } else {
                    Text(whisperPrompt.getLanguagePrompt(for: selectedLanguage))
                        .ink(16, line: 24)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
                        .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
                }
            }
            .padding(.top, 12)

            InkRows {
                InkRow("Add space after paste", info: InkInfo(
                    title: "Trailing Space",
                    message: "Automatically add a space after pasted text. Useful for space-delimited languages."
                ), isOn: $appendTrailingSpace)
                InkRow("Fit into the sentence", info: InkInfo(
                    title: "Fit Into the Sentence",
                    message: "When you dictate into the middle of a sentence, leave out the capital at the start and the full stop at the end. Works in apps that show their text to Accessibility."
                ), isOn: $fitsIntoSentence)
                InkRow("Automatic text formatting", info: InkInfo(
                    title: "Automatic Text Formatting",
                    message: "Apply intelligent text formatting to break large block of text into paragraphs."
                ), isOn: $isTextFormattingEnabled)
                InkRow("Voice Activity Detection (VAD)", info: InkInfo(
                    title: "Voice Activity Detection",
                    message: "Detect speech segments and filter out silence to improve accuracy of local models."
                ), isOn: $isVADEnabled)
                InkRow("Remove filler words", info: InkInfo(
                    title: "Filler Words",
                    message: "These words are taken out of every transcript. Separate them with commas."
                ), isOn: $removesFillerWords)
            }
            .padding(.top, 12)
            
            if removesFillerWords {
                HStack(spacing: 8) {
                    InkField("Words to remove, separated by commas", text: $fillerWords)
                    if fillerWords != FillerWords.standard {
                        InkButton(icon: .redo, name: "Restore the standard filler words", height: 40) { fillerWords = FillerWords.standard }
                    }
                }
                .padding(.top, 10)
            }
        }
        // Reset the editor when language changes
        .onChange(of: selectedLanguage) { oldValue, newValue in
            if isEditing {
                customPrompt = whisperPrompt.getLanguagePrompt(for: selectedLanguage)
            }
        }
    }
} 
