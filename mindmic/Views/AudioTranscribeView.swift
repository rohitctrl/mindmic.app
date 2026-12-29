import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import AVFoundation

struct AudioTranscribeView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var whisperState: WhisperState
    @StateObject private var transcriptionManager = AudioTranscriptionManager.shared
    @State private var isDropTargeted = false
    @State private var selectedFiles: [URL] = []
    @State private var isEnhancementEnabled = false
    @State private var selectedPromptId: UUID?
    
    var body: some View {
        InkPage {
            InkHeader("Transcribe", "Audio", art: .noise)
        } content: {
            VStack(alignment: .leading, spacing: 26) {
                if transcriptionManager.isProcessing {
                    processingView
                } else if !selectedFiles.isEmpty {
                    selectedFileView
                } else if !transcriptionManager.results.isEmpty {
                    dropStrip
                } else {
                    dropZoneView
                }
                
                // Show the results, the newest first
                ForEach(transcriptionManager.results) { transcription in
                    TranscriptionResultView(transcription: transcription)
                }
            }
            .padding(.horizontal, 36)
            .padding(.top, 26)
            .padding(.bottom, 32)
        }
        .onDrop(of: [.fileURL, .data, .audio, .movie], isTargeted: $isDropTargeted) { providers in
            guard !transcriptionManager.isProcessing else { return false }
            providers.forEach(handleDroppedFile)
            return true
        }
        .inkAlert(
            "Error",
            message: transcriptionManager.errorMessage,
            isPresented: Binding(
                get: { transcriptionManager.errorMessage != nil },
                set: { if !$0 { transcriptionManager.errorMessage = nil } }
            )
        )
        .onReceive(NotificationCenter.default.publisher(for: .openFileForTranscription)) { notification in
            if let url = notification.userInfo?["url"] as? URL {
                // Do not auto-start; only select file for manual transcription
                validateAndSetAudioFile(url)
            }
        }
        .onChange(of: transcriptionManager.isProcessing) { _, isProcessing in
            // Files that did not work can be tried again.
            if !isProcessing { transcriptionManager.failedFiles.forEach(add) }
        }
    }
    
    /// A file is over the page, and it would be accepted.
    private var isWaitingForDrop: Bool {
        isDropTargeted && !transcriptionManager.isProcessing
    }
    
    private var dropZoneView: some View {
        ZStack(alignment: .topLeading) {
            InkTone(spacing: 12, color: isWaitingForDrop ? Ink.hot : Ink.print) { point, _ in
                pow(max(0, (point.y - 150) / 390), 1.5) * 0.95
            }
            VStack(alignment: .leading, spacing: 22) {
                InkTitle("Drop audio or", "video files here", size: 56, leading: 0.92)
                HStack(spacing: 16) {
                    Text("or").ink(18, line: 25)
                    InkButton("Choose Files", action: selectFiles)
                }
            }
            .padding(30)
        }
        .foregroundStyle(isWaitingForDrop ? Ink.onPink : Ink.ink)
        .inkOnPink(isWaitingForDrop)
        .background(isWaitingForDrop ? Ink.pink : .clear)
        .overlay(alignment: .bottomLeading) {
            Text("Supported formats: WAV, MP3, M4A, AIFF, MP4, MOV")
                .ink(15, .semibold, line: 21)
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .inkCornerSlip()
        }
        .inkFrame(height: 544)
    }
    
    /// What is left of the drop zone while a result is shown.
    private var dropStrip: some View {
        ZStack {
            InkTone(spacing: 10, color: isWaitingForDrop ? Ink.hot : Ink.print) { point, size in
                pow(max(0, (point.x / size.width - 0.376) / 0.633), 1.4) * 0.8
            }
            HStack(spacing: 12) {
                Text("Drop audio or video files here").ink(20, .heavy, tracking: -0.03, line: 24)
                Spacer(minLength: 0)
                HStack(spacing: 12) {
                    Text("or").inkBody()
                    InkButton("Choose Files", size: .medium, action: selectFiles)
                }
                .padding(.leading, 12)
                .background(isWaitingForDrop ? Ink.pink : Ink.paper)
            }
            .padding(.horizontal, 22)
        }
        .foregroundStyle(isWaitingForDrop ? Ink.onPink : Ink.ink)
        .inkOnPink(isWaitingForDrop)
        .background(isWaitingForDrop ? Ink.pink : .clear)
        .inkFrame(height: 88)
    }
    
    private var selectedFileView: some View {
        VStack(alignment: .leading, spacing: 0) {
            GeometryReader { proxy in
                VStack(alignment: .leading, spacing: 8) {
                    let width = proxy.size.width - 30 - 266
                    if selectedFiles.count == 1 {
                        Text("Audio file selected:").ink(17, .semibold, line: 24)
                        InkTitle.fitting(selectedFiles[0].lastPathComponent, width: width)
                    } else {
                        Text("Audio files selected:").ink(17, .semibold, line: 24)
                        InkTitle.fitting("\(selectedFiles.count) files", width: width)
                        Text(selectedFiles.map(\.lastPathComponent).joined(separator: ", "))
                            .ink(15, .semibold, line: 21)
                            .lineLimit(4)
                            .frame(width: width, alignment: .leading)
                    }
                }
                .padding(.horizontal, 30)
                .padding(.vertical, 28)
            }
            .overlay(alignment: .bottomTrailing) {
                HStack(alignment: .bottom, spacing: 12) {
                    ForEach(Array([46, 96, 150, 84, 120, 206, 132, 64, 170, 110].enumerated()), id: \.offset) { _, height in
                        Rectangle().frame(width: 13, height: CGFloat(height))
                    }
                }
                .padding(.trailing, 8)
                .accessibilityHidden(true)
            }
            .frame(height: 272)
            .foregroundStyle(Ink.onPink)
            .background(Ink.pink)
            InkRule(2)
            
            VStack(alignment: .leading, spacing: 0) {
                // AI Enhancement Settings
                if let enhancementService = whisperState.getEnhancementService() {
                    HStack {
                        Text("AI Enhancement").inkLabel().accessibilityHidden(true)
                        Spacer()
                        Toggle("AI Enhancement", isOn: $isEnhancementEnabled)
                            .toggleStyle(.ink)
                            .onChange(of: isEnhancementEnabled) { oldValue, newValue in
                                enhancementService.isEnhancementEnabled = newValue
                            }
                    }
                    .frame(height: 57)
                    .onAppear {
                        // Initialize local state from enhancement service
                        isEnhancementEnabled = enhancementService.isEnhancementEnabled
                        selectedPromptId = enhancementService.selectedPromptId
                    }
                    
                    if isEnhancementEnabled {
                        InkRule.row
                        promptRow(enhancementService)
                    }
                }
                
                // Action Buttons in a row
                HStack(spacing: 12) {
                    InkButton("Start Transcription") {
                        let files = selectedFiles
                        // A file that is opened in the meantime waits for its turn here.
                        selectedFiles = []
                        transcriptionManager.startProcessing(
                            urls: files,
                            modelContext: modelContext,
                            whisperState: whisperState
                        )
                    }
                    
                    InkButton("Add Files", kind: .outlined, action: selectFiles)
                    InkButton(selectedFiles.count == 1 ? "Remove File" : "Remove All", kind: .outlined) { selectedFiles = [] }
                }
                .padding(.top, 20)
            }
            .padding(.horizontal, 30)
            .padding(.top, 14)
            Spacer(minLength: 0)
        }
        .inkFrame(height: 544)
    }
    
    // Prompt Selection
    private func promptRow(_ enhancementService: AIEnhancementService) -> some View {
        HStack {
            Text("Prompt:").inkLabel()
            Spacer()
            if enhancementService.allPrompts.isEmpty {
                Text("No prompts available").inkNote()
            } else {
                let promptBinding = Binding<UUID>(
                    get: {
                        selectedPromptId ?? enhancementService.allPrompts.first?.id ?? UUID()
                    },
                    set: { newValue in
                        selectedPromptId = newValue
                        enhancementService.selectedPromptId = newValue
                    }
                )
                let title = enhancementService.allPrompts.first { $0.id == promptBinding.wrappedValue }?.title ?? ""
                
                InkPicker(title: "Prompt", value: title, selection: promptBinding, width: 220, options: enhancementService.allPrompts.map { InkOption($0.id, $0.title, icon: $0.icon.ink) })
            }
        }
        .frame(height: 62)
    }
    
    private var processingView: some View {
        let phase = transcriptionManager.processingPhase
        let current = steps.firstIndex(of: phase) ?? (phase == .completed ? steps.count : 0)
        return ZStack(alignment: .topLeading) {
            InkTone.glow(fromRight: 144, fromBottom: 140, reach: 330, strength: 1, spacing: 14)
            VStack(alignment: .leading, spacing: 26) {
                InkTitle(lines: title(of: phase), size: 56, leading: 0.92)
                if transcriptionManager.files.count > 1, phase != .completed {
                    Text("File \(transcriptionManager.fileIndex + 1) of \(transcriptionManager.files.count): \(transcriptionManager.files[transcriptionManager.fileIndex].lastPathComponent)")
                        .ink(17, .semibold, line: 24)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                if phase != .completed {
                    InkBusyDots(size: 22, spacing: 9, grows: true)
                }
            }
            .padding(30)
        }
        .overlay(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    HStack(spacing: 12) {
                        ZStack {
                            if index < current {
                                InkSymbol(.tick, size: 18, weight: 2.6)
                            } else if index == current {
                                InkSymbol(.right, size: 18, weight: 3)
                            }
                        }
                        .frame(width: 18, height: 18)
                        Text(step.message).ink(17, index == current ? .heavy : .regular, line: 24)
                    }
                    .foregroundStyle(index == current ? Ink.ink : Ink.soft)
                    .frame(height: 42)
                    .accessibilityElement(children: .combine)
                    .accessibilityValue(index < current ? "Done" : index == current ? "In progress" : "")
                }
            }
            .padding(.leading, 30)
            .padding(.trailing, 24)
            .padding(.vertical, 12)
            .inkCornerSlip()
        }
        .inkFrame(height: 544)
    }
    
    /// What happens to a file, in order. Enhancing only shows when it will really happen.
    private var steps: [AudioTranscriptionManager.ProcessingPhase] {
        let service = whisperState.getEnhancementService()
        let enhances = service.map { $0.isEnhancementEnabled && $0.isConfigured } ?? false
        return [.loading, .processingAudio, .transcribing] + (enhances || transcriptionManager.processingPhase == .enhancing ? [.enhancing] : [])
    }
    
    /// The message of a step, set in short lines.
    private func title(of phase: AudioTranscriptionManager.ProcessingPhase) -> [String] {
        switch phase {
        case .idle: return []
        case .loading: return ["Loading", "transcription", "model..."]
        case .processingAudio: return ["Processing audio", "file for", "transcription..."]
        case .transcribing: return ["Transcribing", "audio..."]
        case .enhancing: return ["Enhancing", "transcription", "with AI..."]
        case .completed: return ["Transcription", "completed!"]
        }
    }
    
    private func selectFiles() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [
            .audio, .movie
        ]
        
        if panel.runModal() == .OK {
            panel.urls.forEach(add)
        }
    }
    
    private func add(_ url: URL) {
        if !selectedFiles.contains(url) { selectedFiles.append(url) }
    }
    
    private func handleDroppedFile(_ provider: NSItemProvider) {
        // List of type identifiers to try
        let typeIdentifiers = [
            UTType.fileURL.identifier,
            UTType.audio.identifier,
            UTType.movie.identifier,
            UTType.data.identifier,
            "public.file-url"
        ]
        
        // Try each type identifier
        for typeIdentifier in typeIdentifiers {
            if provider.hasItemConformingToTypeIdentifier(typeIdentifier) {
                provider.loadItem(forTypeIdentifier: typeIdentifier, options: nil) { (item, error) in
                    if let error = error {
                        print("Error loading dropped file with type \(typeIdentifier): \(error)")
                        return
                    }
                    
                    var fileURL: URL?
                    
                    if let url = item as? URL {
                        fileURL = url
                    } else if let data = item as? Data {
                        // Try to create URL from data
                        if let url = URL(dataRepresentation: data, relativeTo: nil) {
                            fileURL = url
                        } else if let urlString = String(data: data, encoding: .utf8),
                                  let url = URL(string: urlString) {
                            fileURL = url
                        }
                    } else if let urlString = item as? String {
                        fileURL = URL(string: urlString)
                    }
                    
                    if let finalURL = fileURL {
                        DispatchQueue.main.async {
                            self.validateAndSetAudioFile(finalURL)
                        }
                        return
                    }
                }
                break // Stop trying other types once we find a compatible one
            }
        }
    }
    
    private func validateAndSetAudioFile(_ url: URL) {
        print("Attempting to validate file: \(url.path)")
        
        // Check if file exists
        guard FileManager.default.fileExists(atPath: url.path) else {
            print("File does not exist at path: \(url.path)")
            return
        }
        
        // Try to access security scoped resource
        let accessing = url.startAccessingSecurityScopedResource()
        defer {
            if accessing {
                url.stopAccessingSecurityScopedResource()
            }
        }
        
        // Validate file type
        guard SupportedMedia.isSupported(url: url) else { return }
        
        print("File validated successfully: \(url.lastPathComponent)")
        add(url)
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}
