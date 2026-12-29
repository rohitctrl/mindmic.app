import SwiftUI

struct APIKeyManagementView: View {
    @EnvironmentObject private var aiService: AIService
    @State private var apiKey: String = ""
    @State private var showAlert = false
    @State private var alertMessage = ""
    @State private var isVerifying = false
    @State private var ollamaBaseURL: String = UserDefaults.standard.string(forKey: "ollamaBaseURL") ?? "http://localhost:11434"
    @State private var ollamaModels: [OllamaService.OllamaModel] = []
    @State private var selectedOllamaModel: String = UserDefaults.standard.string(forKey: "ollamaSelectedModel") ?? "mistral"
    @State private var isCheckingOllama = false
    @State private var isEditingURL = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 16) {
                Text("AI Provider Integration")
                    .inkHeading()
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                // Ollama has a status of its own further down
                if aiService.selectedProvider == .onDevice {
                    InkStatus(OnDeviceCleanup.status == .ready ? "Ready" : "Not available", isOn: OnDeviceCleanup.status == .ready)
                } else if aiService.selectedProvider != .ollama {
                    InkStatus(aiService.isAPIKeyValid ? "Connected to \(aiService.selectedProvider.rawValue)" : "Not connected", isOn: aiService.isAPIKeyValid)
                }
            }
            Text("Enhance your transcriptions with AI")
                .inkNote()
                .padding(.top, 3)
            
            HStack(alignment: .top, spacing: 14) {
                // Provider Selection
                labeled("AI Provider") {
                    InkPicker(title: "AI Provider", value: aiService.selectedProvider.rawValue, selection: $aiService.selectedProvider, options: AIProvider.allCases.filter { $0 != .elevenLabs && $0 != .deepgram }.map { InkOption($0, $0.rawValue) })
                }
                .onChange(of: aiService.selectedProvider) { oldValue, newValue in
                    if aiService.selectedProvider == .ollama {
                        checkOllamaConnection()
                    }
                }
                
                // Model Selection
                Group {
                    if aiService.selectedProvider == .openRouter {
                        labeled("Model") {
                            HStack(spacing: 8) {
                                if aiService.availableModels.isEmpty {
                                    Text("No models loaded").ink(15).inkSoft()
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                } else {
                                    modelPicker
                                }
                                
                                InkButton(icon: .redo, name: "Refresh models", height: 40) {
                                    Task {
                                        await aiService.fetchOpenRouterModels()
                                    }
                                }
                            }
                            .frame(height: 40)
                        }
                    } else if !aiService.availableModels.isEmpty &&
                                aiService.selectedProvider != .ollama &&
                                aiService.selectedProvider != .custom {
                        labeled("Model") { modelPicker }
                    } else {
                        Color.clear.frame(height: 1)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.top, 14)
            
            switch aiService.selectedProvider {
            case .onDevice:
                onDeviceNote.padding(.top, 14)
            case .ollama:
                ollamaConfiguration.padding(.top, 24)
            case .custom:
                customConfiguration.padding(.top, 24)
            default:
                Group {
                    if aiService.isAPIKeyValid {
                        savedKey
                    } else {
                        keyEntry
                    }
                }
                .padding(.top, 14)
            }
        }
        .inkAlert("Error", message: alertMessage, isPresented: $showAlert)
        .onAppear {
            if aiService.selectedProvider == .ollama {
                checkOllamaConnection()
            }
        }
    }
    
    private func labeled<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).inkCaption()
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    private var modelPicker: some View {
        let isOpenRouter = aiService.selectedProvider == .openRouter
        return InkPicker(
            title: "Model",
            value: aiService.currentModel,
            selection: Binding(get: { aiService.currentModel }, set: { aiService.selectModel($0) }),
            filters: isOpenRouter ? [.free] : [],
            options: aiService.availableModels.map {
                InkOption($0, $0, mark: isOpenRouter && aiService.isFreeOpenRouterModel($0) ? InkMenuFilter.free.mark : nil)
            }
        )
    }
    
    private var onDeviceNote: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(OnDeviceCleanup.status.explanation).inkBody()
            if OnDeviceCleanup.status == .ready {
                Text("Uses Apple Intelligence. It fixes punctuation and removes filler words and slips. If it changes more than that, Mindmic keeps your own words. Your other prompts work too, but bigger models follow them better. Context Awareness is not used.")
                    .inkNote()
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - API key
    
    private var savedKey: some View {
        labeled("API Key") {
            HStack(spacing: 10) {
                InkValue(String(repeating: "•", count: 40))
                    .accessibilityLabel("Saved")
                InkButton("Remove Key", icon: .trash, kind: .outlined, size: .medium, height: 40) {
                    aiService.clearAPIKey()
                }
            }
        }
    }
    
    private var keyEntry: some View {
        VStack(alignment: .leading, spacing: 14) {
            labeled("Enter your API Key") {
                InkField("API Key", text: $apiKey, isSecure: true)
            }
            HStack(spacing: 14) {
                verifyButton
                Text(hasFreePlan ? "Free" : "Paid").ink(14, .semibold, line: 20).inkSoft()
                Spacer(minLength: 0)
                if let keyURL {
                    Button {
                        NSWorkspace.shared.open(keyURL)
                    } label: {
                        HStack(spacing: 7) {
                            Text("Get API Key")
                            InkSymbol(.external, size: 15)
                        }
                    }
                    .buttonStyle(InkLinkStyle())
                }
            }
        }
    }
    
    private var verifyButton: some View {
        HStack(spacing: 12) {
            InkButton("Verify and Save", icon: .tick, size: .medium) {
                isVerifying = true
                aiService.saveAPIKey(apiKey) { success in
                    isVerifying = false
                    if !success {
                        alertMessage = "Invalid API key. Please check and try again."
                        showAlert = true
                    }
                    apiKey = ""
                }
            }
            .disabled(isVerifying)
            
            if isVerifying { InkBusyDots() }
        }
    }
    
    private var hasFreePlan: Bool {
        [.groq, .gemini, .cerebras].contains(aiService.selectedProvider)
    }
    
    /// Where the chosen provider hands out keys.
    private var keyURL: URL? {
        switch aiService.selectedProvider {
        case .groq: URL(string: "https://console.groq.com/keys")
        case .openAI: URL(string: "https://platform.openai.com/api-keys")
        case .gemini: URL(string: "https://makersuite.google.com/app/apikey")
        case .anthropic: URL(string: "https://console.anthropic.com/settings/keys")
        case .mistral: URL(string: "https://console.mistral.ai/api-keys")
        case .elevenLabs: URL(string: "https://elevenlabs.io/speech-synthesis")
        case .deepgram: URL(string: "https://console.deepgram.com/api-keys")
        case .openRouter: URL(string: "https://openrouter.ai/keys")
        case .cerebras: URL(string: "https://cloud.cerebras.ai/")
        case .ollama, .custom, .onDevice: nil
        }
    }
    
    // MARK: - Ollama
    
    private var ollamaConfiguration: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                Text("Ollama Configuration")
                    .inkHeading()
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                if isCheckingOllama {
                    HStack(spacing: 10) {
                        InkBusyDots()
                        Text("Checking...").ink(15, .bold, line: 20)
                    }
                } else {
                    InkStatus(ollamaModels.isEmpty ? "Disconnected" : "Connected", isOn: !ollamaModels.isEmpty)
                }
            }
            
            labeled("Server URL") {
                HStack(spacing: 8) {
                    if isEditingURL {
                        InkField("Base URL", text: $ollamaBaseURL, startsFocused: true)
                        InkButton("Save", icon: .tick, size: .medium, height: 40) {
                            aiService.updateOllamaBaseURL(ollamaBaseURL)
                            checkOllamaConnection()
                            isEditingURL = false
                        }
                    } else {
                        InkValue(ollamaBaseURL)
                        InkButton(icon: .pencil, name: "Edit the server URL", height: 40) { isEditingURL = true }
                        InkButton(icon: .redo, name: "Reset the server URL", height: 40) {
                            ollamaBaseURL = "http://localhost:11434"
                            aiService.updateOllamaBaseURL(ollamaBaseURL)
                            checkOllamaConnection()
                        }
                    }
                }
            }
            
            labeled("Model") {
                HStack(spacing: 8) {
                    if ollamaModels.isEmpty {
                        HStack(spacing: 9) {
                            InkSymbol(.warning, size: 18)
                            Text("No models available").ink(15, .semibold, line: 20)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        InkPicker(title: "Model", value: selectedOllamaModel, selection: $selectedOllamaModel, options: ollamaModels.map { InkOption($0.name, $0.name) })
                        .onChange(of: selectedOllamaModel) { oldValue, newValue in
                            aiService.updateSelectedOllamaModel(newValue)
                        }
                    }
                    
                    InkButton(isCheckingOllama ? "Refreshing..." : "Refresh", icon: .redo, kind: .outlined, size: .medium, height: 40) {
                        checkOllamaConnection()
                    }
                    .disabled(isCheckingOllama)
                }
            }
            
            // Help text for troubleshooting
            if ollamaModels.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Troubleshooting").inkSubheading()
                    bulletPoint("Ensure Ollama is installed and running")
                    bulletPoint("Check if the server URL is correct")
                    bulletPoint("Verify you have at least one model pulled")
                    Button("Learn More") {
                        NSWorkspace.shared.open(URL(string: "https://ollama.ai/download")!)
                    }
                    .buttonStyle(InkLinkStyle())
                    .padding(.top, 6)
                }
                .padding(.top, 6)
            }
        }
    }
    
    // MARK: - Custom provider
    
    private var customConfiguration: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Custom Provider Configuration")
                    .inkHeading()
                    .accessibilityAddTraits(.isHeader)
                HStack(spacing: 9) {
                    InkSymbol(.info, size: 18)
                    Text("Requires OpenAI-compatible API endpoint").ink(14, .semibold, line: 20)
                }
            }
            
            // Configuration Fields
            if aiService.isAPIKeyValid {
                labeled("API Endpoint URL") { InkValue(aiService.customBaseURL) }
                labeled("Model") { InkValue(aiService.customModel) }
                savedKey
            } else {
                VStack(spacing: 10) {
                    InkField("API Endpoint URL (e.g., https://api.example.com/v1/chat/completions)", text: $aiService.customBaseURL)
                    InkField("Model Name (e.g., gpt-4o-mini, claude-3-5-sonnet-20240620)", text: $aiService.customModel)
                    InkField("API Key", text: $apiKey, isSecure: true)
                }
                verifyButton
                    .disabled(aiService.customBaseURL.isEmpty || aiService.customModel.isEmpty || apiKey.isEmpty)
            }
        }
    }
    
    private func checkOllamaConnection() {
        isCheckingOllama = true
        aiService.checkOllamaConnection { connected in
            if connected {
                Task {
                    ollamaModels = await aiService.fetchOllamaModels()
                    isCheckingOllama = false
                }
            } else {
                ollamaModels = []
                isCheckingOllama = false
                alertMessage = "Could not connect to Ollama. Please check if Ollama is running and the base URL is correct."
                showAlert = true
            }
        }
    }
    
    private func bulletPoint(_ text: String) -> some View {
        HStack(spacing: 10) {
            Circle().fill(Ink.hot).frame(width: 7, height: 7)
            Text(text).ink(15, line: 22)
        }
    }
}
