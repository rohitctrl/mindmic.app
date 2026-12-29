import SwiftUI

struct ConfigurationView: View {
    let mode: ConfigurationMode
    let powerModeManager: PowerModeManager
    let onClose: () -> Void
    @EnvironmentObject var enhancementService: AIEnhancementService
    @EnvironmentObject var aiService: AIService
    
    // State for configuration
    @State private var configName: String = "New Power Mode"
    @State private var selectedEmoji: String = "💼"
    @State private var isShowingEmojiPicker = false
    @State private var isShowingAppPicker = false
    @State private var isAIEnhancementEnabled: Bool
    @State private var selectedPromptId: UUID?
    @State private var selectedTranscriptionModelName: String?
    @State private var selectedLanguage: String?
    @State private var installedApps: [(url: URL, name: String, bundleId: String, icon: NSImage)] = []
    @State private var searchText = ""
    
    // Validation state
    @State private var validationErrors: [PowerModeValidationError] = []
    @State private var showValidationAlert = false
    
    // New state for AI provider and model
    @State private var selectedAIProvider: String?
    @State private var selectedAIModel: String?
    
    // App and Website configurations
    @State private var selectedAppConfigs: [AppConfig] = []
    @State private var websiteConfigs: [URLConfig] = []
    @State private var newWebsiteURL: String = ""
    
    // New state for screen capture toggle
    @State private var useScreenCapture = false
    @State private var isAutoSendEnabled = false
    @State private var isDefault = false
    @State private var triggerWords: [String] = []
    @State private var command = ""
    @State private var pastesCommandOutput = false
    
    // State for prompt editing (similar to EnhancementSettingsView)
    @State private var isEditingPrompt = false
    @State private var selectedPromptForEdit: CustomPrompt?
    @State private var promptToDelete: CustomPrompt?

    private func languageSelectionDisabled() -> Bool {
        guard let selectedModelName = effectiveModelName,
              let model = whisperState.allAvailableModels.first(where: { $0.name == selectedModelName })
        else {
            return false
        }
        return model.provider == .parakeet || model.provider == .gemini
    }
    
    // Whisper state for model selection
    @EnvironmentObject private var whisperState: WhisperState
    
    // Computed property to check if current config is the default
    private var isCurrentConfigDefault: Bool {
        if case .edit(let config) = mode {
            return config.isDefault
        }
        return false
    }
    
    private var filteredApps: [(url: URL, name: String, bundleId: String, icon: NSImage)] {
        if searchText.isEmpty {
            return installedApps
        }
        return installedApps.filter { app in
            app.name.localizedCaseInsensitiveContains(searchText) ||
            app.bundleId.localizedCaseInsensitiveContains(searchText)
        }
    }
    
    // Simplified computed property for effective model name
    private var effectiveModelName: String? {
        if let model = selectedTranscriptionModelName {
            return model
        }
        return whisperState.currentTranscriptionModel?.name
    }
    
    init(mode: ConfigurationMode, powerModeManager: PowerModeManager, onClose: @escaping () -> Void) {
        self.mode = mode
        self.powerModeManager = powerModeManager
        self.onClose = onClose
        
        // Always fetch the most current configuration data
        switch mode {
        case .add:
            _isAIEnhancementEnabled = State(initialValue: true)
            _selectedPromptId = State(initialValue: nil)
            _selectedTranscriptionModelName = State(initialValue: nil)
            _selectedLanguage = State(initialValue: nil)
            _configName = State(initialValue: "")
            _selectedEmoji = State(initialValue: "✏️")
            _useScreenCapture = State(initialValue: false)
            _isAutoSendEnabled = State(initialValue: false)
            _isDefault = State(initialValue: false)
            // Default to current global AI provider/model for new configurations - use UserDefaults only
            _selectedAIProvider = State(initialValue: UserDefaults.standard.string(forKey: "selectedAIProvider"))
            _selectedAIModel = State(initialValue: nil) // Initialize to nil and set it after view appears
        case .edit(let config):
            // Get the latest version of this config from PowerModeManager
            let latestConfig = powerModeManager.getConfiguration(with: config.id) ?? config
            _isAIEnhancementEnabled = State(initialValue: latestConfig.isAIEnhancementEnabled)
            _selectedPromptId = State(initialValue: latestConfig.selectedPrompt.flatMap { UUID(uuidString: $0) })
            _selectedTranscriptionModelName = State(initialValue: latestConfig.selectedTranscriptionModelName)
            _selectedLanguage = State(initialValue: latestConfig.selectedLanguage)
            _configName = State(initialValue: latestConfig.name)
            _selectedEmoji = State(initialValue: latestConfig.emoji)
            _selectedAppConfigs = State(initialValue: latestConfig.appConfigs ?? [])
            _websiteConfigs = State(initialValue: latestConfig.urlConfigs ?? [])
            _useScreenCapture = State(initialValue: latestConfig.useScreenCapture)
            _isAutoSendEnabled = State(initialValue: latestConfig.isAutoSendEnabled)
            _isDefault = State(initialValue: latestConfig.isDefault)
            _triggerWords = State(initialValue: latestConfig.triggerWords)
            _command = State(initialValue: latestConfig.command ?? "")
            _pastesCommandOutput = State(initialValue: latestConfig.pastesCommandOutput)
            _selectedAIProvider = State(initialValue: latestConfig.selectedAIProvider)
            _selectedAIModel = State(initialValue: latestConfig.selectedAIModel)
        }
    }
    
    var body: some View {
        InkPage(width: .infinity) {
            InkHeader(mode.isAdding ? "Add Power" : "Edit Power", "Mode", art: .bolt)
        } content: {
            nameBar
                .inkBand(vertical: 18)
            InkRule(2)
            VStack(alignment: .leading, spacing: 0) {
                defaultRow
                triggerGroup
                transcriptionGroup
                enhancementGroup
                InkGroup("Advanced") {
                    InkRow(
                        "Auto Send",
                        note: "Automatically presses the Return/Enter key after pasting text.",
                        info: InkInfo(title: "Auto Send", message: "Automatically presses the Return/Enter key after pasting text. This is useful for chat applications or forms where it's not necessary to make changes to the transcribed text"),
                        isOn: $isAutoSendEnabled
                    )
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Run a command").inkLabel()
                        InkField("For example: cat >> ~/Desktop/notes.txt", text: $command)
                        Text("Runs in a shell and gets the transcript as its input, instead of pasting it. Leave this empty to paste as usual.")
                            .inkNote()
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 12)
                    if !trimmedCommand.isEmpty {
                        InkRow("Paste what the command prints", isOn: $pastesCommandOutput)
                    }
                }
                InkRule(2)
                InkButton(mode.isAdding ? "Add New Power Mode" : "Save Changes", icon: mode.isAdding ? .plus : .tick, action: saveConfiguration)
                    .disabled(!canSave)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.vertical, 20)
            }
            .inkBand(vertical: 0)
        }
        .inkSheet(isPresented: $isShowingAppPicker) {
            AppPickerSheet(
                installedApps: filteredApps,
                selectedAppConfigs: $selectedAppConfigs,
                searchText: $searchText,
                onDismiss: { isShowingAppPicker = false }
            )
        }
        .inkSheet(isPresented: $isEditingPrompt) {
            PromptEditorView(mode: .add) { isEditingPrompt = false }
        }
        .inkSheet(item: $selectedPromptForEdit) { prompt in
            PromptEditorView(mode: .edit(prompt)) { selectedPromptForEdit = nil }
        }
        .inkAlert(
            "Delete Prompt?",
            message: "\"\(promptToDelete?.title ?? "")\" will be deleted everywhere, not only in this power mode.",
            isPresented: Binding(get: { promptToDelete != nil }, set: { if !$0 { promptToDelete = nil } }),
            actions: [.cancel, InkAlertAction("Delete", .destructive, icon: .trash) { [promptToDelete] in
                if let promptToDelete { deletePrompt(promptToDelete) }
            }]
        )
        .powerModeValidationAlert(errors: validationErrors, isPresented: $showValidationAlert)
        .onChange(of: enhancementService.customPrompts.map(\.id)) { old, new in
            // A prompt made from here is meant for this power mode.
            if let added = new.first(where: { !old.contains($0) }) { selectedPromptId = added }
        }
        .onChange(of: effectiveModelName, initial: true) {
            // A model that only knows English needs no choice.
            if let model = effectiveModel, !model.isMultilingualModel, !languageSelectionDisabled(), selectedLanguage == nil {
                selectedLanguage = "en"
            }
        }
        .onAppear {
            // Set AI provider and model for new power modes after environment objects are available
            if case .add = mode {
                if selectedAIProvider == nil {
                    selectedAIProvider = aiService.selectedProvider.rawValue
                }
                if selectedAIModel == nil || selectedAIModel?.isEmpty == true {
                    selectedAIModel = aiService.currentModel
                }
            }
            
            // Select first prompt if AI enhancement is enabled and no prompt is selected
            if isAIEnhancementEnabled && selectedPromptId == nil {
                selectedPromptId = enhancementService.allPrompts.first?.id
            }
        }
    }
    
    // MARK: - Name and default
    
    private var nameBar: some View {
        HStack(spacing: 14) {
            Button {
                isShowingEmojiPicker.toggle()
            } label: {
                PowerModeEmoji(selectedEmoji, isOn: true)
            }
            .buttonStyle(InkBareStyle())
            .accessibilityLabel("Emoji \(selectedEmoji)")
            .help("Choose an emoji")
            .popover(isPresented: $isShowingEmojiPicker, arrowEdge: .bottom) {
                EmojiPickerView(
                    selectedEmoji: $selectedEmoji,
                    isPresented: $isShowingEmojiPicker
                )
            }
            InkField("Name your power mode", text: $configName, startsFocused: true, isTitle: true)
                .frame(maxWidth: 330)
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                if case .edit(let config) = mode {
                    InkButton("Delete", icon: .trash, kind: .outlined, size: .medium) {
                        powerModeManager.removeConfiguration(with: config.id)
                        onClose()
                    }
                }
                InkButton("Cancel", kind: .outlined, size: .medium, action: onClose)
                    .keyboardShortcut(.cancelAction)
            }
        }
    }
    
    private var defaultRow: some View {
        HStack(spacing: 7) {
            Toggle(isOn: $isDefault) {
                Text("Set as default power mode").inkLabel()
            }
            .toggleStyle(.inkCheckbox)
            InkInfoButton(info: InkInfo(
                title: "Default Power Mode",
                message: "Default power mode is used when no specific app or website matches are found"
            ))
        }
        .frame(height: 56)
    }
    
    // MARK: - When to Trigger
    
    private var triggerGroup: some View {
        InkGroup("When to Trigger") {
            HStack {
                Text("Applications").inkLabel()
                Spacer(minLength: 12)
                InkButton("Add App", icon: .plus, kind: .outlined, size: .small) {
                    loadInstalledApps()
                    isShowingAppPicker = true
                }
            }
            .padding(.top, 1)
            Group {
                if selectedAppConfigs.isEmpty {
                    Text("No applications added").inkNote()
                } else {
                    InkFlow(spacing: 12) {
                        ForEach(selectedAppConfigs) { appConfig in
                            appTile(appConfig)
                        }
                    }
                    .padding(.top, 6)
                }
            }
            .padding(.top, 6)
            .padding(.bottom, 22)
            
            Text("Websites").inkLabel()
            HStack(spacing: 8) {
                InkField("Enter website URL (e.g., google.com)", text: $newWebsiteURL, onSubmit: addWebsite)
                InkButton(icon: .plus, name: "Add website", kind: .filled, height: 40, action: addWebsite)
                    .disabled(newWebsiteURL.isEmpty)
            }
            .padding(.top, 8)
            Group {
                if websiteConfigs.isEmpty {
                    Text("No websites added").inkNote()
                } else {
                    InkFlow(spacing: 8) {
                        ForEach(websiteConfigs) { urlConfig in
                            websiteChip(urlConfig)
                        }
                    }
                }
            }
            .padding(.top, 10)
            .padding(.bottom, 22)
            
            Text("Spoken").inkLabel().padding(.bottom, 6)
            TriggerWordsEditor(triggerWords: $triggerWords, note: "Say one of these first, in any app, to use this power mode for that dictation. Mindmic leaves the words out.")
        }
    }
    
    private func appTile(_ appConfig: AppConfig) -> some View {
        VStack(spacing: 5) {
            PowerModeAppIcon(bundleId: appConfig.bundleIdentifier, size: 40)
            Text(appConfig.appName)
                .ink(13, .semibold, line: 16)
                .lineLimit(1)
        }
        .padding(.horizontal, 7)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .frame(width: 96)
        .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
        .overlay(alignment: .topTrailing) {
            InkCornerCross(name: "Remove \(appConfig.appName)") {
                selectedAppConfigs.removeAll(where: { $0.id == appConfig.id })
            }
        }
        .help(appConfig.appName)
    }
    
    private func websiteChip(_ urlConfig: URLConfig) -> some View {
        HStack(spacing: 8) {
            InkSymbol(.globe, size: 16)
            Text(urlConfig.url)
                .ink(15, .semibold, line: 20)
                .lineLimit(1)
                .truncationMode(.middle)
            Button {
                websiteConfigs.removeAll(where: { $0.id == urlConfig.id })
            } label: {
                InkSymbol(.cross, size: 13, weight: 2.6).padding(6)
            }
            .buttonStyle(InkBareStyle())
            .padding(-6)
            .accessibilityLabel("Remove \(urlConfig.url)")
        }
        .padding(.horizontal, 10)
        .frame(height: 34)
        .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
    }
    
    // MARK: - Transcription
    
    private var effectiveModel: (any TranscriptionModel)? {
        whisperState.allAvailableModels.first { $0.name == effectiveModelName }
    }
    
    private var transcriptionGroup: some View {
        InkGroup("Transcription") {
            if whisperState.usableModels.isEmpty {
                Text("No transcription models available. Please connect to a cloud service or download a local model in the AI Models tab.")
                    .inkBody()
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 8)
            } else {
                // The same model that is saved if nothing is chosen here.
                let name = effectiveModelName ?? whisperState.usableModels.first?.name
                InkRow("Model") {
                    InkPicker(
                        title: "Model",
                        value: whisperState.allAvailableModels.first { $0.name == name }?.displayName ?? name ?? "",
                        selection: Binding(get: { name }, set: { selectedTranscriptionModelName = $0 }),
                        width: 250,
                        options: whisperState.usableModels.map { InkOption($0.name, $0.displayName) }
                    )
                }
            }
            
            if languageSelectionDisabled() {
                InkRow("Language") {
                    Text("Autodetected").ink(16, .semibold, line: 21).foregroundStyle(Ink.soft)
                }
            } else if let model = effectiveModel, model.isMultilingualModel {
                let language = selectedLanguage ?? UserDefaults.standard.string(forKey: "SelectedLanguage") ?? "auto"
                InkRow("Language") {
                    InkPicker(
                        title: "Language",
                        value: model.supportedLanguages[language] ?? language.uppercased(),
                        selection: Binding(get: { language }, set: { selectedLanguage = $0 }),
                        width: 250,
                        options: LanguageSelectionView.options(model.supportedLanguages)
                    )
                }
            }
        }
    }
    
    // MARK: - AI Enhancement
    
    private var enhancementGroup: some View {
        InkGroup("AI Enhancement") {
            InkRow("Enable AI Enhancement", isOn: $isAIEnhancementEnabled)
                .onChange(of: isAIEnhancementEnabled) { _, newValue in
                    if newValue {
                        if selectedAIProvider == nil {
                            selectedAIProvider = aiService.selectedProvider.rawValue
                        }
                        if selectedAIModel == nil {
                            selectedAIModel = aiService.currentModel
                        }
                    }
                }
            
            if isAIEnhancementEnabled {
                let provider = selectedAIProvider.flatMap(AIProvider.init) ?? aiService.selectedProvider
                InkRow("AI Provider") {
                    if aiService.connectedProviders.isEmpty {
                        Text("No providers connected").inkNote(16)
                    } else {
                        InkPicker(
                            title: "AI Provider",
                            value: provider.rawValue,
                            selection: Binding(get: { provider }, set: { newValue in
                                guard newValue != provider else { return }
                                selectedAIProvider = newValue.rawValue
                                aiService.selectedProvider = newValue
                                selectedAIModel = newValue.defaultModel
                            }),
                            width: 250,
                            options: aiService.connectedProviders.filter { $0 != .elevenLabs && $0 != .deepgram }.map { InkOption($0, $0.rawValue) }
                        )
                    }
                }
                
                if provider != .custom, provider != .onDevice {
                    InkRow("AI Model") {
                        aiModelControl(provider)
                    }
                }
                
                InkRow("Enhancement Prompt") {
                    promptMenu
                }
                InkRow("Context Awareness", isOn: $useScreenCapture)
            }
        }
    }
    
    @ViewBuilder
    private func aiModelControl(_ provider: AIProvider) -> some View {
        if aiService.availableModels.isEmpty {
            Text(provider == .openRouter ? "No models loaded" : "No models available").inkNote(16)
        } else {
            let models = provider == .openRouter || provider == .ollama ? aiService.availableModels : provider.availableModels
            let model = selectedAIModel.flatMap { $0.isEmpty ? nil : $0 } ?? aiService.currentModel
            HStack(spacing: 8) {
                InkPicker(
                    title: "AI Model",
                    value: model,
                    selection: Binding(get: { model }, set: { newValue in
                        selectedAIModel = newValue
                        aiService.selectModel(newValue)
                    }),
                    width: provider == .openRouter ? 202 : 250,
                    filters: provider == .openRouter ? [.free] : [],
                    options: models.map { InkOption($0, $0, mark: provider == .openRouter && aiService.isFreeOpenRouterModel($0) ? InkMenuFilter.free.mark : nil) }
                )
                if provider == .openRouter {
                    InkButton(icon: .redo, name: "Refresh models", height: 40) {
                        Task {
                            await aiService.fetchOpenRouterModels()
                        }
                    }
                }
            }
        }
    }
    
    private var promptMenu: some View {
        let selectedPrompt = enhancementService.allPrompts.first { $0.id == selectedPromptId }
        return InkMenu(title: "Enhancement Prompt", value: selectedPrompt?.title ?? "Choose a prompt", width: 250) {
            var actions: [InkMenuItem] = []
            if let selectedPrompt {
                actions.append(InkMenuItem("Edit \"\(selectedPrompt.title)\"...", icon: .pencil) { selectedPromptForEdit = selectedPrompt })
                if !selectedPrompt.isPredefined {
                    actions.append(InkMenuItem("Delete \"\(selectedPrompt.title)\"...", icon: .trash) { promptToDelete = selectedPrompt })
                }
            }
            actions.append(InkMenuItem("Add New Prompt...", icon: .plus) { isEditingPrompt = true })
            return [
                .choices(enhancementService.allPrompts.map { InkOption($0.id, $0.title, icon: $0.icon.ink) }, selection: $selectedPromptId),
                InkMenuSection(nil, actions),
            ]
        }
    }
    
    private func deletePrompt(_ prompt: CustomPrompt) {
        enhancementService.deletePrompt(prompt)
        if selectedPromptId == prompt.id {
            selectedPromptId = enhancementService.allPrompts.first?.id
        }
    }
    
    // MARK: - Saving
    
    private var trimmedCommand: String { command.trimmingCharacters(in: .whitespacesAndNewlines) }
    
    private func withVoiceAndCommand(_ config: PowerModeConfig) -> PowerModeConfig {
        var config = config
        config.triggerWords = triggerWords
        config.command = trimmedCommand.isEmpty ? nil : trimmedCommand
        config.pastesCommandOutput = pastesCommandOutput
        return config
    }
    
    private var canSave: Bool {
        return !configName.isEmpty
    }
    
    private func addWebsite() {
        guard !newWebsiteURL.isEmpty else { return }
        
        let cleanedURL = powerModeManager.cleanURL(newWebsiteURL)
        let urlConfig = URLConfig(url: cleanedURL)
        websiteConfigs.append(urlConfig)
        newWebsiteURL = ""
    }
    
    private func toggleAppSelection(_ app: (url: URL, name: String, bundleId: String, icon: NSImage)) {
        if let index = selectedAppConfigs.firstIndex(where: { $0.bundleIdentifier == app.bundleId }) {
            selectedAppConfigs.remove(at: index)
        } else {
            let appConfig = AppConfig(bundleIdentifier: app.bundleId, appName: app.name)
            selectedAppConfigs.append(appConfig)
        }
    }
    
    private func getConfigForForm() -> PowerModeConfig {
        switch mode {
        case .add:
                return PowerModeConfig(
                name: configName,
                emoji: selectedEmoji,
                appConfigs: selectedAppConfigs.isEmpty ? nil : selectedAppConfigs,
                urlConfigs: websiteConfigs.isEmpty ? nil : websiteConfigs,
                    isAIEnhancementEnabled: isAIEnhancementEnabled,
                    selectedPrompt: selectedPromptId?.uuidString,
                    selectedTranscriptionModelName: selectedTranscriptionModelName,
                    selectedLanguage: selectedLanguage,
                    useScreenCapture: useScreenCapture,
                    selectedAIProvider: selectedAIProvider,
                    selectedAIModel: selectedAIModel,
                    isAutoSendEnabled: isAutoSendEnabled,
                    isDefault: isDefault
                )
        case .edit(let config):
            var updatedConfig = config
            updatedConfig.name = configName
            updatedConfig.emoji = selectedEmoji
            updatedConfig.isAIEnhancementEnabled = isAIEnhancementEnabled
            updatedConfig.selectedPrompt = selectedPromptId?.uuidString
            updatedConfig.selectedTranscriptionModelName = selectedTranscriptionModelName
            updatedConfig.selectedLanguage = selectedLanguage
            updatedConfig.appConfigs = selectedAppConfigs.isEmpty ? nil : selectedAppConfigs
            updatedConfig.urlConfigs = websiteConfigs.isEmpty ? nil : websiteConfigs
            updatedConfig.useScreenCapture = useScreenCapture
            updatedConfig.isAutoSendEnabled = isAutoSendEnabled
            updatedConfig.selectedAIProvider = selectedAIProvider
            updatedConfig.selectedAIModel = selectedAIModel
            updatedConfig.isDefault = isDefault
            return updatedConfig
        }
    }
    
    private func loadInstalledApps() {
        // Get both user-installed and system applications
        let userAppURLs = FileManager.default.urls(for: .applicationDirectory, in: .userDomainMask)
        let localAppURLs = FileManager.default.urls(for: .applicationDirectory, in: .localDomainMask)
        let systemAppURLs = FileManager.default.urls(for: .applicationDirectory, in: .systemDomainMask)
        let allAppURLs = userAppURLs + localAppURLs + systemAppURLs
        
        var allApps: [URL] = []
        
        func scanDirectory(_ baseURL: URL, depth: Int = 0) {
            // Prevent infinite recursion in case of circular symlinks
            guard depth < 5 else { return }
            
            guard let enumerator = FileManager.default.enumerator(
                at: baseURL,
                includingPropertiesForKeys: [.isApplicationKey, .isDirectoryKey, .isSymbolicLinkKey],
                options: [.skipsHiddenFiles]
            ) else { return }
            
            for item in enumerator {
                guard let url = item as? URL else { continue }
                
                let resolvedURL = url.resolvingSymlinksInPath()
                
                // If it's an app, add it and skip descending into it
                if resolvedURL.pathExtension == "app" {
                    allApps.append(resolvedURL)
                    enumerator.skipDescendants()
                    continue
                }
                
                // Check if this is a symlinked directory we should traverse manually
                var isDirectory: ObjCBool = false
                if url != resolvedURL && 
                   FileManager.default.fileExists(atPath: resolvedURL.path, isDirectory: &isDirectory) && 
                   isDirectory.boolValue {
                    // This is a symlinked directory - traverse it manually
                    enumerator.skipDescendants()
                    scanDirectory(resolvedURL, depth: depth + 1)
                }
            }
        }
        
        // Scan all app directories
        for baseURL in allAppURLs {
            scanDirectory(baseURL)
        }
        
        installedApps = allApps.compactMap { url in
            guard let bundle = Bundle(url: url),
                  let bundleId = bundle.bundleIdentifier,
                  let name = (bundle.infoDictionary?["CFBundleName"] as? String) ??
                            (bundle.infoDictionary?["CFBundleDisplayName"] as? String) else {
                return nil
            }
            
            let icon = NSWorkspace.shared.icon(forFile: url.path)
            return (url: url, name: name, bundleId: bundleId, icon: icon)
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
    
    private func saveConfiguration() {
        
        
        let config = withVoiceAndCommand(getConfigForForm())
        
        // Only validate when the user explicitly tries to save
        let validator = PowerModeValidator(powerModeManager: powerModeManager)
        validationErrors = validator.validateForSave(config: config, mode: mode)
        
        if !validationErrors.isEmpty {
            showValidationAlert = true
            return
        }
        
        // Saving it here is the user's word that it may run.
        if let command = config.command { TranscriptCommand.approve(command) }
        
        // If validation passes, save the configuration
        switch mode {
        case .add:
            powerModeManager.addConfiguration(config)
        case .edit:
            powerModeManager.updateConfiguration(config)
        }
        
        // Handle default flag separately to ensure only one config is default
        if isDefault {
            powerModeManager.setAsDefault(configId: config.id)
        }
        
        onClose()
    }
}
