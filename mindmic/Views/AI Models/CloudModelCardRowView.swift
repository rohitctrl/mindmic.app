import SwiftUI
import AppKit

// MARK: - Cloud Model Card View
struct CloudModelCardView: View {
    let model: CloudModel
    let isCurrent: Bool
    var setDefaultAction: () -> Void
    
    @EnvironmentObject private var whisperState: WhisperState
    @StateObject private var aiService = AIService()
    @State private var isExpanded = false
    @State private var apiKey = ""
    @State private var isVerifying = false
    @State private var verificationStatus: VerificationStatus = .none
    @State private var isConfiguredState: Bool = false
    
    enum VerificationStatus {
        case none, verifying, success, failure
    }
    
    private var isConfigured: Bool {
        APIKeyStore.shared.key(for: providerKey) != nil
    }
    
    private var providerKey: String {
        switch model.provider {
        case .groq:
            return "GROQ"
        case .elevenLabs:
            return "ElevenLabs"
        case .deepgram:
            return "Deepgram"
        case .mistral:
            return "Mistral"
        case .gemini:
            return "Gemini"
        default:
            return model.provider.rawValue
        }
    }
    
    var body: some View {
        ModelRow(name: model.displayName, tags: [tag], note: model.description) {
            ModelFact(model.provider.rawValue, icon: .cloud)
            ModelFact(model.language, icon: .globe)
            ModelScore("Accuracy", model.accuracy * 10)
        } extra: {
            // Expandable configuration section
            if isExpanded {
                configurationSection
                    .padding(.top, 14)
            }
        } actions: {
            if isCurrent {
                // The tag next to the name says it
            } else if isConfiguredState {
                InkButton("Set as Default", kind: .outlined, size: .medium, action: setDefaultAction)
            } else {
                InkButton("Configure", icon: .sliders, size: .medium) {
                    withAnimation(.easeOut(duration: 0.2)) {
                        isExpanded.toggle()
                    }
                }
            }
            
            if isConfiguredState {
                ModelMenu(model: model.displayName) {
                    [InkMenuItem("Remove API Key", icon: .trash) { clearAPIKey() }]
                }
            }
        }
        .onAppear {
            loadSavedAPIKey()
            isConfiguredState = isConfigured
        }
    }
    
    private var tag: InkTag {
        if isCurrent { return InkTag("Default") }
        return InkTag(isConfiguredState ? "Configured" : "Setup Required", .outline)
    }
    
    private var configurationSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("API Key Configuration").inkSubheading()
            
            HStack(spacing: 8) {
                InkField("Enter your \(model.provider.rawValue) API key", text: $apiKey, isSecure: true)
                    .disabled(isVerifying)
                
                InkButton(isVerifying ? "Verifying..." : "Verify", size: .medium, height: 40, action: verifyAPIKey)
                    .disabled(apiKey.isEmpty || isVerifying)
            }
            
            if verificationStatus == .failure {
                verdict("Invalid API key. Please check your key and try again.", icon: .cross)
            } else if verificationStatus == .success {
                verdict("API key verified successfully!", icon: .tick)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 18)
        .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
    }
    
    private func verdict(_ text: String, icon: InkIcon) -> some View {
        HStack(spacing: 8) {
            InkSymbol(icon, size: 14, weight: 2.6)
            Text(text).ink(14, .semibold, line: 20)
        }
    }
    
    private func loadSavedAPIKey() {
        if let savedKey = APIKeyStore.shared.key(for: providerKey) {
            apiKey = savedKey
            verificationStatus = .success
        }
    }
    
    private func verifyAPIKey() {
        guard !apiKey.isEmpty else { return }
        
        isVerifying = true
        verificationStatus = .verifying
        
        switch model.provider {
        case .groq:
            aiService.selectedProvider = .groq
        case .elevenLabs:
            aiService.selectedProvider = .elevenLabs
        case .deepgram:
            aiService.selectedProvider = .deepgram
        case .mistral:
            aiService.selectedProvider = .mistral
        case .gemini:
            aiService.selectedProvider = .gemini
        default:
            // This case should ideally not be hit for cloud models in this view
            print("Warning: verifyAPIKey called for unsupported provider \(model.provider.rawValue)")
            isVerifying = false
            verificationStatus = .failure
            return
        }
        
        aiService.saveAPIKey(apiKey) { isValid in
            DispatchQueue.main.async {
                self.isVerifying = false
                if isValid {
                    self.verificationStatus = .success
                    // Save the API key
                    APIKeyStore.shared.set(self.apiKey, for: self.providerKey)
                    self.isConfiguredState = true
                    
                    // Collapse the configuration section after successful verification
                    withAnimation(.easeInOut(duration: 0.3)) {
                        self.isExpanded = false
                    }
                } else {
                    self.verificationStatus = .failure
                }
                
                // Restore original provider
                // aiService.selectedProvider = originalProvider // This line was removed as per the new_code
            }
        }
    }
    
    private func clearAPIKey() {
        APIKeyStore.shared.remove(providerKey)
        apiKey = ""
        verificationStatus = .none
        isConfiguredState = false
        
        // If this model is currently the default, clear it
        if isCurrent {
            Task {
                await MainActor.run {
                    whisperState.currentTranscriptionModel = nil
                    UserDefaults.standard.removeObject(forKey: "CurrentTranscriptionModel")
                }
            }
        }
        
        withAnimation(.easeInOut(duration: 0.3)) {
            isExpanded = false
        }
    }
}
