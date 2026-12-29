import SwiftUI

struct PerformanceAnalysisView: View {
    let transcriptions: [Transcription]
    let onClose: () -> Void
    private let analysis: AnalysisResult

    init(transcriptions: [Transcription], onClose: @escaping () -> Void) {
        self.transcriptions = transcriptions
        self.onClose = onClose
        self.analysis = Self.analyze(transcriptions: transcriptions)
    }

    var body: some View {
        InkSheet("Performance Analysis", width: 680) {
            Button(action: onClose) {
                InkSymbol(.cross, size: 22, weight: 2.6).padding(8)
            }
            .buttonStyle(InkBareStyle())
            .accessibilityLabel("Close")
            .help("Close")
            .padding(.trailing, -8)
        } content: {
            InkFit {
                VStack(alignment: .leading, spacing: 0) {
                    summarySection
                    
                    if !analysis.transcriptionModels.isEmpty {
                        transcriptionPerformanceSection
                    }
                    
                    if !analysis.enhancementModels.isEmpty {
                        enhancementPerformanceSection
                    }
                    
                    systemInfoSection
                }
            }
        }
    }

    private var summarySection: some View {
        HStack(spacing: 0) {
            summary("\(analysis.totalTranscripts)", "Total Transcripts")
            Rectangle().fill(Ink.ink).frame(width: 2)
            summary("\(analysis.totalWithTranscriptionData)", "Analyzable")
            Rectangle().fill(Ink.ink).frame(width: 2)
            summary("\(analysis.totalEnhancedFiles)", "Enhanced")
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func summary(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).ink(46, .heavy, tracking: -0.055, line: 44).lineLimit(1).minimumScaleFactor(0.5)
            Text(label).inkCaption()
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var transcriptionPerformanceSection: some View {
        let fastest = analysis.transcriptionModels.map(\.speedFactor).max() ?? 0
        return section("Transcription Models") {
            ForEach(Array(analysis.transcriptionModels.enumerated()), id: \.element.id) { index, model in
                if index > 0 { InkRule.row }
                VStack(alignment: .leading, spacing: 9) {
                    ModelHeadline(model: model, value: String(format: "%.1fx", model.speedFactor), label: "Faster than Real-time")
                    // The bars compare the models: the fastest one fills the width.
                    GeometryReader { proxy in
                        Rectangle().fill(Ink.hot)
                            .frame(width: fastest > 0 ? max(2, proxy.size.width * model.speedFactor / fastest) : 0)
                    }
                    .frame(height: 16)
                    .accessibilityHidden(true)
                    HStack(spacing: 22) {
                        detail("Avg. Audio", formatDuration(model.avgAudioDuration))
                        detail("Avg. Process Time", String(format: "%.2f s", model.avgProcessingTime))
                    }
                }
                .padding(.vertical, 14)
            }
        }
    }

    private var enhancementPerformanceSection: some View {
        section("Enhancement Models") {
            ForEach(Array(analysis.enhancementModels.enumerated()), id: \.element.id) { index, model in
                if index > 0 { InkRule.row }
                ModelHeadline(model: model, value: String(format: "%.2f s", model.avgProcessingTime), label: "Avg. Enhancement Time")
                    .padding(.top, 8)
                    .padding(.bottom, 14)
            }
        }
    }

    private var systemInfoSection: some View {
        section("System Information") {
            HStack(alignment: .top, spacing: 34) {
                ForEach([("Device", getMacModel()), ("Processor", getCPUInfo()), ("Memory", getMemoryInfo())], id: \.0) { label, value in
                    VStack(alignment: .leading, spacing: 0) {
                        Text(label).inkCaption()
                        Text(value).ink(17, .bold, line: 24)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 20)
        }
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            InkRule(2)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).inkSubheading().accessibilityAddTraits(.isHeader)
                content()
            }
            .padding(.horizontal, 24)
            .padding(.top, 14)
        }
    }

    private func detail(_ label: String, _ value: String) -> some View {
        (Text(label + " ") + Text(value).font(InkFont.font(14, .bold))).ink(14, line: 20)
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.minute, .second]
        formatter.unitsStyle = .abbreviated
        return formatter.string(from: duration) ?? "0s"
    }

    // MARK: - Analysis Logic
    
    struct AnalysisResult {
        let totalTranscripts: Int
        let totalWithTranscriptionData: Int
        let totalAudioDuration: TimeInterval
        let totalEnhancedFiles: Int
        let transcriptionModels: [ModelStat]
        let enhancementModels: [ModelStat]
    }

    struct ModelStat: Identifiable {
        let id = UUID()
        let name: String
        let fileCount: Int
        let totalProcessingTime: TimeInterval
        let avgProcessingTime: TimeInterval
        let avgAudioDuration: TimeInterval
        let speedFactor: Double // RTFX
    }

    static func analyze(transcriptions: [Transcription]) -> AnalysisResult {
        let totalTranscripts = transcriptions.count
        let totalWithTranscriptionData = transcriptions.filter { $0.transcriptionDuration != nil }.count
        let totalAudioDuration = transcriptions.reduce(0) { $0 + $1.duration }
        let totalEnhancedFiles = transcriptions.filter { $0.enhancedText != nil && $0.enhancementDuration != nil }.count
        
        let transcriptionStats = processStats(
            for: transcriptions,
            modelNameKeyPath: \.transcriptionModelName,
            durationKeyPath: \.transcriptionDuration,
            audioDurationKeyPath: \.duration
        )
        
        let enhancementStats = processStats(
            for: transcriptions,
            modelNameKeyPath: \.aiEnhancementModelName,
            durationKeyPath: \.enhancementDuration
        )
        
        return AnalysisResult(
            totalTranscripts: totalTranscripts,
            totalWithTranscriptionData: totalWithTranscriptionData,
            totalAudioDuration: totalAudioDuration,
            totalEnhancedFiles: totalEnhancedFiles,
            transcriptionModels: transcriptionStats,
            enhancementModels: enhancementStats
        )
    }
    
    static func processStats(for transcriptions: [Transcription],
                             modelNameKeyPath: KeyPath<Transcription, String?>,
                             durationKeyPath: KeyPath<Transcription, TimeInterval?>,
                             audioDurationKeyPath: KeyPath<Transcription, TimeInterval>? = nil) -> [ModelStat] {
        
        let relevantTranscriptions = transcriptions.filter {
            $0[keyPath: modelNameKeyPath] != nil && $0[keyPath: durationKeyPath] != nil
        }
        
        let groupedByModel = Dictionary(grouping: relevantTranscriptions) {
            $0[keyPath: modelNameKeyPath] ?? "Unknown"
        }
        
        return groupedByModel.map { modelName, items in
            let fileCount = items.count
            let totalProcessingTime = items.reduce(0) { $0 + ($1[keyPath: durationKeyPath] ?? 0) }
            let avgProcessingTime = totalProcessingTime / Double(fileCount)
            
            let totalAudioDuration = items.reduce(0) { $0 + $1.duration }
            let avgAudioDuration = totalAudioDuration / Double(fileCount)
            
            var speedFactor = 0.0
            if let audioDurationKeyPath = audioDurationKeyPath, totalProcessingTime > 0 {
                speedFactor = totalAudioDuration / totalProcessingTime
            }
            
            return ModelStat(
                name: modelName,
                fileCount: fileCount,
                totalProcessingTime: totalProcessingTime,
                avgProcessingTime: avgProcessingTime,
                avgAudioDuration: avgAudioDuration,
                speedFactor: speedFactor
            )
        }.sorted { $0.avgProcessingTime < $1.avgProcessingTime }
    }
}

// MARK: - Helper Functions for System Info

private func getMacModel() -> String {
    var size = 0
    sysctlbyname("hw.model", nil, &size, nil, 0)
    var machine = [CChar](repeating: 0, count: size)
    sysctlbyname("hw.model", &machine, &size, nil, 0)
    return String(cString: machine)
}

private func getCPUInfo() -> String {
    var size = 0
    sysctlbyname("machdep.cpu.brand_string", nil, &size, nil, 0)
    var buffer = [CChar](repeating: 0, count: size)
    sysctlbyname("machdep.cpu.brand_string", &buffer, &size, nil, 0)
    return String(cString: buffer)
}

private func getMemoryInfo() -> String {
    let totalMemory = ProcessInfo.processInfo.physicalMemory
    return ByteCountFormatter.string(fromByteCount: Int64(totalMemory), countStyle: .memory)
}


// MARK: - Subviews

/// The name of a model on the left, its main number on the right.
private struct ModelHeadline: View {
    let model: PerformanceAnalysisView.ModelStat
    let value: String
    let label: String

    var body: some View {
        HStack(alignment: .bottom, spacing: 16) {
            VStack(alignment: .leading, spacing: 0) {
                Text(model.name)
                    .ink(19, .bold, tracking: -0.015, line: 22)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(model.fileCount == 1 ? "1 transcript" : "\(model.fileCount) transcripts").inkNote()
            }
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(value).ink(34, .heavy, tracking: -0.05, line: 32)
                Text(label).ink(15, .semibold, line: 21)
            }
            .fixedSize()
        }
        .accessibilityElement(children: .combine)
    }
}
