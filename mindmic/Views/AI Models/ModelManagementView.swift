import SwiftUI
import SwiftData
import AppKit
import UniformTypeIdentifiers

enum ModelFilter: String, CaseIterable, Identifiable {
    case recommended = "Recommended"
    case local = "Local"
    case cloud = "Cloud"
    case custom = "Custom"
    var id: String { self.rawValue }
}

struct ModelManagementView: View {
    @ObservedObject var whisperState: WhisperState
    @State private var customModelToEdit: CustomCloudModel?
    @StateObject private var aiService = AIService()
    @StateObject private var customModelManager = CustomModelManager.shared
    @EnvironmentObject private var enhancementService: AIEnhancementService
    @Environment(\.modelContext) private var modelContext
    @StateObject private var whisperPrompt = WhisperPrompt()
    @ObservedObject private var warmupCoordinator = WhisperModelWarmupCoordinator.shared

    @State private var selectedFilter: ModelFilter = .recommended
    @State private var isShowingSettings = false
    
    // State for the unified alert
    @State private var isShowingDeleteAlert = false
    @State private var alertTitle = ""
    @State private var alertMessage = ""
    @State private var deleteActionClosure: () -> Void = {}

    var body: some View {
        InkPage {
            InkHeader("AI Models", art: .load)
            currentModelSection
        } content: {
            availableModelsSection
                .padding(.horizontal, 36)
                .padding(.bottom, 32)
        }
        .inkAlert(
            alertTitle,
            message: alertMessage,
            isPresented: $isShowingDeleteAlert,
            actions: [.cancel, InkAlertAction("Delete", .destructive, icon: .trash, action: deleteActionClosure)]
        )
    }
    
    /// The model in use and its language, side by side.
    private var currentModelSection: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Default Model").inkCaption()
                    InkTitle.fitting(whisperState.currentTranscriptionModel?.displayName ?? "No model selected", width: 256, sizes: [36, 30, 26, 22], limit: 2)
                }
                .accessibilityElement(children: .combine)
                .padding(.leading, 36)
                .frame(width: 314, alignment: .leading)
                
                LanguageSelectionView(whisperState: whisperState, displayMode: .full, whisperPrompt: whisperPrompt)
                    .padding(.leading, 22)
                    .padding(.trailing, 20)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.top, 18)
            .padding(.bottom, 12)
            .frame(minHeight: 114, alignment: .top)
            .overlay(alignment: .topLeading) {
                Rectangle().fill(Ink.ink).frame(width: 2).padding(.leading, 312)
            }
            InkRule(2)
        }
    }
    
    private var availableModelsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                InkTabs(
                    options: ModelFilter.allCases.map { ($0 as ModelFilter?, $0.rawValue) },
                    selection: Binding(
                        get: { isShowingSettings ? nil : selectedFilter },
                        set: { filter in
                            selectedFilter = filter ?? selectedFilter
                            isShowingSettings = false
                        }
                    )
                )
                
                Spacer()
                
                InkButton(icon: .sliders, name: "Model settings", kind: isShowingSettings ? .filled : .outlined) {
                    isShowingSettings.toggle()
                }
                .accessibilityAddTraits(isShowingSettings ? .isSelected : [])
            }
            .padding(.top, 18)
            .padding(.bottom, 14)
            
            if isShowingSettings {
                ModelSettingsView(whisperPrompt: whisperPrompt)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    if selectedFilter == .custom {
                        AddCustomModelCardView(
                            customModelManager: customModelManager,
                            editingModel: customModelToEdit,
                            onCancel: { customModelToEdit = nil }
                        ) {
                            // Refresh the models when a new custom model is added
                            whisperState.refreshAllAvailableModels()
                            customModelToEdit = nil // Clear editing state
                        }
                        .padding(.bottom, 22)
                    }
                    
                    ForEach(filteredModels, id: \.id) { model in
                        let isWarming = (model as? LocalModel).map { localModel in
                            warmupCoordinator.isWarming(modelNamed: localModel.name)
                        } ?? false

                        ModelCardRowView(
                            model: model,
                            whisperState: whisperState, 
                            isDownloaded: whisperState.availableModels.contains { $0.name == model.name },
                            isCurrent: whisperState.currentTranscriptionModel?.name == model.name,
                            downloadProgress: whisperState.downloadProgress,
                            modelURL: whisperState.availableModels.first { $0.name == model.name }?.url,
                            isWarming: isWarming,
                            deleteAction: {
                                if let customModel = model as? CustomCloudModel {
                                    alertTitle = "Delete Custom Model"
                                    alertMessage = "Are you sure you want to delete the custom model '\(customModel.displayName)'?"
                                    deleteActionClosure = {
                                        customModelManager.removeCustomModel(withId: customModel.id)
                                        whisperState.refreshAllAvailableModels()
                                    }
                                    isShowingDeleteAlert = true
                                } else if let downloadedModel = whisperState.availableModels.first(where: { $0.name == model.name }) {
                                    alertTitle = "Delete Model"
                                    alertMessage = "Are you sure you want to delete the model '\(downloadedModel.name)'?"
                                    deleteActionClosure = {
                                        Task {
                                            await whisperState.deleteModel(downloadedModel)
                                        }
                                    }
                                    isShowingDeleteAlert = true
                                }
                            },
                            setDefaultAction: {
                                Task {
                                    await whisperState.setDefaultTranscriptionModel(model)
                                }
                            },
                            downloadAction: {
                                if let localModel = model as? LocalModel {
                                    Task { await whisperState.downloadModel(localModel) }
                                }
                            },
                            editAction: model.provider == .custom ? { customModel in
                                customModelToEdit = customModel
                            } : nil
                        )
                    }
                    
                    // Import button at the end of the Local list
                    if selectedFilter == .local {
                        importButton
                            .padding(.top, 18)
                    }
                }
            }
        }
    }
    
    private var importButton: some View {
        // The "i" is a button of its own, so it lies on top, in the gap after the text
        let label = HStack(spacing: 12) {
            InkSymbol(.save)
            Text("Import Local Model…")
            Color.clear.frame(width: 17, height: 17)
        }
        return Button(action: presentImportPanel) { label }
            .buttonStyle(InkButtonStyle(kind: .outlined, height: 64, fillsWidth: true))
            .overlay {
                label
                    .font(InkFont.font(16, .bold))
                    .hidden()
                    .overlay(alignment: .trailing) {
                        InkInfoButton(info: InkInfo(
                            title: "Import local Whisper models",
                            message: "Add a custom fine-tuned whisper model to use with Mindmic. Select the downloaded .bin file."
                        ), size: 17)
                    }
            }
    }

    private var filteredModels: [any TranscriptionModel] {
        switch selectedFilter {
        case .recommended:
            return whisperState.allAvailableModels.filter {
                let recommendedNames = ["parakeet-tdt-0.6b-v3", "ggml-base.en", "ggml-large-v3-turbo-q5_0", "ggml-large-v3-turbo", "whisper-large-v3-turbo"]
                return recommendedNames.contains($0.name)
            }.sorted { model1, model2 in
                let recommendedOrder = ["parakeet-tdt-0.6b-v3", "ggml-base.en", "ggml-large-v3-turbo-q5_0", "ggml-large-v3-turbo", "whisper-large-v3-turbo"]
                let index1 = recommendedOrder.firstIndex(of: model1.name) ?? Int.max
                let index2 = recommendedOrder.firstIndex(of: model2.name) ?? Int.max
                return index1 < index2
            }
        case .local:
            return whisperState.allAvailableModels.filter { $0.provider == .local || $0.provider == .nativeApple || $0.provider == .parakeet }
        case .cloud:
            let cloudProviders: [ModelProvider] = [.groq, .elevenLabs, .deepgram, .mistral, .gemini]
            return whisperState.allAvailableModels.filter { cloudProviders.contains($0.provider) }
        case .custom:
            return whisperState.allAvailableModels.filter { $0.provider == .custom }
        }
    }

    // MARK: - Import Panel
    private func presentImportPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.init(filenameExtension: "bin")!]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.resolvesAliases = true
        panel.title = "Select a Whisper ggml .bin model"
        if panel.runModal() == .OK, let url = panel.url {
            Task { @MainActor in
                await whisperState.importLocalModel(from: url)
            }
        }
    }
}
