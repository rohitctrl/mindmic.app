import Foundation
import SwiftUI
import AVFoundation
import SwiftData
import os

@MainActor
class AudioTranscriptionManager: ObservableObject {
    static let shared = AudioTranscriptionManager()
    
    @Published var isProcessing = false
    @Published var processingPhase: ProcessingPhase = .idle
    @Published var currentTranscription: Transcription?
    @Published var errorMessage: String?
    /// The results of the files that were started together, the newest first.
    @Published private(set) var results: [Transcription] = []
    @Published private(set) var files: [URL] = []
    @Published private(set) var fileIndex = 0
    /// Files that did not work, so the user can try them again.
    @Published private(set) var failedFiles: [URL] = []
    
    private var currentTask: Task<Void, Error>?
    private let audioProcessor = AudioProcessor()
    private let logger = Logger(subsystem: "com.rohitk.Mindmic", category: "AudioTranscriptionManager")
    
    // Transcription services - will be initialized when needed
    private var localTranscriptionService: LocalTranscriptionService?
    private lazy var cloudTranscriptionService = CloudTranscriptionService()
    private lazy var nativeAppleTranscriptionService = NativeAppleTranscriptionService()
    private var parakeetTranscriptionService: ParakeetTranscriptionService?
    
    enum ProcessingPhase {
        case idle
        case loading
        case processingAudio
        case transcribing
        case enhancing
        case completed
        
        var message: String {
            switch self {
            case .idle:
                return ""
            case .loading:
                return "Loading transcription model..."
            case .processingAudio:
                return "Processing audio file for transcription..."
            case .transcribing:
                return "Transcribing audio..."
            case .enhancing:
                return "Enhancing transcription with AI..."
            case .completed:
                return "Transcription completed!"
            }
        }
    }
    
    private init() {}
    
    /// Transcribes the files one after the other. One that fails does not hold up the others.
    func startProcessing(urls: [URL], modelContext: ModelContext, whisperState: WhisperState) {
        // Cancel any existing processing
        cancelProcessing()
        
        guard !urls.isEmpty else { return }
        isProcessing = true
        errorMessage = nil
        currentTranscription = nil
        results = []
        failedFiles = []
        files = urls
        
        currentTask = Task {
            var problems: [String] = []
            for (index, url) in urls.enumerated() {
                fileIndex = index
                processingPhase = .loading
                do {
                    try await process(url, modelContext: modelContext, whisperState: whisperState)
                } catch {
                    if Task.isCancelled { return }
                    logger.error("Transcription error: \(error.localizedDescription)")
                    failedFiles.append(url)
                    problems.append(urls.count == 1 ? error.localizedDescription : "\(url.lastPathComponent): \(error.localizedDescription)")
                }
            }
            // Its model takes up a lot of memory.
            parakeetTranscriptionService?.cleanup()
            if problems.isEmpty {
                processingPhase = .completed
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                if Task.isCancelled { return }
            } else {
                errorMessage = problems.joined(separator: "\n")
            }
            finishProcessing()
        }
    }
    
    private func process(_ url: URL, modelContext: ModelContext, whisperState: WhisperState) async throws {
        guard let currentModel = whisperState.currentTranscriptionModel else {
            throw TranscriptionError.noModelSelected
        }
        
        // Initialize local transcription service if needed
        if localTranscriptionService == nil {
            localTranscriptionService = LocalTranscriptionService(modelsDirectory: whisperState.modelsDirectory, whisperState: whisperState)
        }
        
        // Initialize parakeet transcription service if needed
        if parakeetTranscriptionService == nil {
            parakeetTranscriptionService = ParakeetTranscriptionService()
        }
        
        // Process audio file
        processingPhase = .processingAudio
        let samples = try await audioProcessor.processAudioToSamples(url)
        
        // Get audio duration
        let audioAsset = AVURLAsset(url: url)
        let duration = CMTimeGetSeconds(try await audioAsset.load(.duration))
        
        // Create permanent copy of the audio file
        let recordingsDirectory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("com.rohitk.Mindmic")
            .appendingPathComponent("Recordings")
        
        let fileName = "transcribed_\(UUID().uuidString).wav"
        let permanentURL = recordingsDirectory.appendingPathComponent(fileName)
        
        try FileManager.default.createDirectory(at: recordingsDirectory, withIntermediateDirectories: true)
        try audioProcessor.saveSamplesAsWav(samples: samples, to: permanentURL)
        
        // Transcribe using appropriate service
        processingPhase = .transcribing
        let transcriptionStart = Date()
        var text: String
        
        switch currentModel.provider {
        case .local:
            text = try await localTranscriptionService!.transcribe(audioURL: permanentURL, model: currentModel)
        case .parakeet:
            text = try await parakeetTranscriptionService!.transcribe(audioURL: permanentURL, model: currentModel)
        case .nativeApple:
            text = try await nativeAppleTranscriptionService.transcribe(audioURL: permanentURL, model: currentModel)
        default: // Cloud models
            text = try await cloudTranscriptionService.transcribe(audioURL: permanentURL, model: currentModel)
        }
        
        let transcriptionDuration = Date().timeIntervalSince(transcriptionStart)
        text = TranscriptionOutputFilter.filter(text)
        text = text.trimmingCharacters(in: .whitespacesAndNewlines)

        let powerModeManager = PowerModeManager.shared
        let activePowerModeConfig = powerModeManager.currentActiveConfiguration
        let powerModeName = (activePowerModeConfig?.isEnabled == true) ? activePowerModeConfig?.name : nil
        let powerModeEmoji = (activePowerModeConfig?.isEnabled == true) ? activePowerModeConfig?.emoji : nil

        if UserDefaults.standard.object(forKey: "IsTextFormattingEnabled") as? Bool ?? true {
            text = WhisperTextFormatter.format(text)
        }

        // Apply word replacements if enabled
        if UserDefaults.standard.bool(forKey: "IsWordReplacementEnabled") {
            text = WordReplacementService.shared.applyReplacements(to: text)
        }
        
        // Handle enhancement if enabled
        if let enhancementService = whisperState.enhancementService,
           enhancementService.isEnhancementEnabled,
           enhancementService.isConfigured {
            processingPhase = .enhancing
            do {
                // inside the enhancement success path where transcription is created
                let (enhancedText, enhancementDuration, promptName) = try await enhancementService.enhance(text)
                let transcription = Transcription(
                    text: text,
                    duration: duration,
                    enhancedText: enhancedText,
                    audioFileURL: permanentURL.absoluteString,
                    transcriptionModelName: currentModel.displayName,
                    aiEnhancementModelName: enhancementService.getAIService()?.currentModel,
                    promptName: promptName,
                    transcriptionDuration: transcriptionDuration,
                    enhancementDuration: enhancementDuration,
                    aiRequestSystemMessage: enhancementService.lastSystemMessageSent,
                    aiRequestUserMessage: enhancementService.lastUserMessageSent,
                    powerModeName: powerModeName,
                    powerModeEmoji: powerModeEmoji
                )
                modelContext.insert(transcription)
                try modelContext.save()
                NotificationCenter.default.post(name: .transcriptionCreated, object: transcription)
                currentTranscription = transcription
            } catch {
                logger.error("Enhancement failed: \(error.localizedDescription)")
                let transcription = Transcription(
                    text: text,
                    duration: duration,
                    audioFileURL: permanentURL.absoluteString,
                    transcriptionModelName: currentModel.displayName,
                    promptName: nil,
                    transcriptionDuration: transcriptionDuration,
                    powerModeName: powerModeName,
                    powerModeEmoji: powerModeEmoji
                )
                modelContext.insert(transcription)
                try modelContext.save()
                NotificationCenter.default.post(name: .transcriptionCreated, object: transcription)
                currentTranscription = transcription
            }
        } else {
            let transcription = Transcription(
                text: text,
                duration: duration,
                audioFileURL: permanentURL.absoluteString,
                transcriptionModelName: currentModel.displayName,
                promptName: nil,
                transcriptionDuration: transcriptionDuration,
                powerModeName: powerModeName,
                powerModeEmoji: powerModeEmoji
            )
            modelContext.insert(transcription)
            try modelContext.save()
            NotificationCenter.default.post(name: .transcriptionCreated, object: transcription)
            currentTranscription = transcription
        }
        
        if let currentTranscription { results.insert(currentTranscription, at: 0) }
    }
    
    func cancelProcessing() {
        currentTask?.cancel()
    }
    
    private func finishProcessing() {
        isProcessing = false
        processingPhase = .idle
        currentTask = nil
    }
    
}

enum TranscriptionError: Error, LocalizedError {
    case noModelSelected
    case transcriptionCancelled
    
    var errorDescription: String? {
        switch self {
        case .noModelSelected:
            return "No transcription model selected"
        case .transcriptionCancelled:
            return "Transcription was cancelled"
        }
    }
}
