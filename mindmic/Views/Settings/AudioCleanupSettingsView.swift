import SwiftUI
import SwiftData

struct AudioCleanupSettingsView: View {
    @EnvironmentObject private var whisperState: WhisperState
    
    // Audio cleanup settings
    @AppStorage("IsTranscriptionCleanupEnabled") private var isTranscriptionCleanupEnabled = false
    @AppStorage("TranscriptionRetentionMinutes") private var transcriptionRetentionMinutes = 24 * 60
    @AppStorage("IsAudioCleanupEnabled") private var isAudioCleanupEnabled = false
    @AppStorage("AudioRetentionPeriod") private var audioRetentionPeriod = 7
    @State private var isPerformingCleanup = false
    @State private var isShowingConfirmation = false
    @State private var cleanupInfo: (fileCount: Int, totalSize: Int64, transcriptions: [Transcription]) = (0, 0, [])
    @State private var showResultAlert = false
    @State private var cleanupResult: (deletedCount: Int, errorCount: Int) = (0, 0)
    @State private var showTranscriptCleanupResult = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Control how Mindmic handles your transcription data and audio recordings for privacy and storage management.")
                .inkNote(15)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 8)
            
            InkRows {
                InkRow("Automatically delete transcript history", isOn: $isTranscriptionCleanupEnabled)
                
                if isTranscriptionCleanupEnabled {
                    transcriptCleanup
                } else {
                    InkRow("Enable automatic audio cleanup", isOn: $isAudioCleanupEnabled)
                    
                    if isAudioCleanupEnabled {
                        audioCleanup
                    }
                }
            }
        }
        .onChange(of: isTranscriptionCleanupEnabled) { _, newValue in
            if newValue {
                AudioCleanupManager.shared.stopAutomaticCleanup()
            } else if isAudioCleanupEnabled {
                AudioCleanupManager.shared.startAutomaticCleanup(modelContext: whisperState.modelContext)
            }
        }
    }
    
    @ViewBuilder
    private var transcriptCleanup: some View {
        InkRow("Delete transcripts older than") {
            InkPicker(
                title: "Delete transcripts older than",
                value: Self.transcriptPeriods.first { $0.minutes == transcriptionRetentionMinutes }?.name ?? "\(transcriptionRetentionMinutes) minutes",
                selection: $transcriptionRetentionMinutes,
                width: 130,
                options: Self.transcriptPeriods.map { InkOption($0.minutes, $0.name) }
            )
        }
        
        Text("Older transcripts will be deleted automatically based on your selection.")
            .inkNote()
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 2)
            .padding(.bottom, 12)
        
        InkButton("Run Transcript Cleanup Now", icon: .trash, kind: .outlined, size: .medium) {
            Task {
                await TranscriptionAutoCleanupService.shared.runManualCleanup(modelContext: whisperState.modelContext)
                await MainActor.run {
                    showTranscriptCleanupResult = true
                }
            }
        }
        .padding(.bottom, 4)
        .inkAlert(
            "Transcript Cleanup",
            message: "Cleanup triggered. Old transcripts are cleaned up according to your retention setting.",
            isPresented: $showTranscriptCleanupResult
        )
    }
    
    @ViewBuilder
    private var audioCleanup: some View {
        InkRow("Keep audio files for") {
            InkPicker(
                title: "Keep audio files for",
                value: "\(audioRetentionPeriod) day\(audioRetentionPeriod == 1 ? "" : "s")",
                selection: $audioRetentionPeriod,
                width: 130,
                options: [1, 3, 7, 14, 30].map { InkOption($0, "\($0) day\($0 == 1 ? "" : "s")") }
            )
        }
        
        Text("Audio files older than the selected period will be automatically deleted, while keeping the text transcripts intact.")
            .inkNote()
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 2)
            .padding(.bottom, 12)
        
        InkButton(isPerformingCleanup ? "Analyzing..." : "Run Cleanup Now", icon: .redo, kind: .outlined, size: .medium) {
            // Start by analyzing what would be cleaned up
            Task {
                // Update UI state
                await MainActor.run {
                    isPerformingCleanup = true
                }
                
                // Get cleanup info
                let info = await AudioCleanupManager.shared.getCleanupInfo(modelContext: whisperState.modelContext)
                
                // Update UI with results
                await MainActor.run {
                    cleanupInfo = info
                    isPerformingCleanup = false
                    isShowingConfirmation = true
                }
            }
        }
        .disabled(isPerformingCleanup)
        .padding(.bottom, 4)
        .inkAlert("Audio Cleanup", message: confirmationMessage, isPresented: $isShowingConfirmation, actions: confirmationActions)
        .inkAlert(
            "Cleanup Complete",
            message: cleanupResult.errorCount > 0
                ? "Successfully deleted \(cleanupResult.deletedCount) audio files. Failed to delete \(cleanupResult.errorCount) files."
                : "Successfully deleted \(cleanupResult.deletedCount) audio files.",
            isPresented: $showResultAlert
        )
    }
    
    private static let transcriptPeriods: [(name: String, minutes: Int)] = [
        ("Immediately", 0),
        ("1 hour", 60),
        ("1 day", 24 * 60),
        ("3 days", 3 * 24 * 60),
        ("7 days", 7 * 24 * 60),
    ]
    
    private var confirmationMessage: String {
        let period = "\(audioRetentionPeriod) day\(audioRetentionPeriod > 1 ? "s" : "")"
        guard cleanupInfo.fileCount > 0 else { return "No audio files found that are older than \(period)." }
        return """
        This will delete \(cleanupInfo.fileCount) audio files older than \(period).
        Total size to be freed: \(AudioCleanupManager.shared.formatFileSize(cleanupInfo.totalSize))
        The text transcripts will be preserved.
        """
    }
    
    private var confirmationActions: [InkAlertAction] {
        guard cleanupInfo.fileCount > 0 else { return [.cancel] }
        return [.cancel, InkAlertAction("Delete \(cleanupInfo.fileCount) Files", .destructive) {
            Task {
                // Update UI state
                await MainActor.run {
                    isPerformingCleanup = true
                }
                
                // Perform cleanup
                let result = await AudioCleanupManager.shared.runCleanupForTranscriptions(
                    modelContext: whisperState.modelContext, 
                    transcriptions: cleanupInfo.transcriptions
                )
                
                // Update UI with results
                await MainActor.run {
                    cleanupResult = result
                    isPerformingCleanup = false
                    showResultAlert = true
                }
            }
        }]
    }
}
