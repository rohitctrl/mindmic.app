import SwiftUI
import AVFoundation

class WaveformGenerator {
    static func generateWaveformSamples(from url: URL, sampleCount: Int = 200) async -> [Float] {
        guard let audioFile = try? AVAudioFile(forReading: url) else { return [] }
        let format = audioFile.processingFormat
        let frameCount = UInt32(audioFile.length)
        let stride = max(1, Int(frameCount) / sampleCount)
        let bufferSize = min(UInt32(4096), frameCount)
        
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: bufferSize) else { return [] }
        
        do {
            var maxValues = [Float](repeating: 0.0, count: sampleCount)
            var sampleIndex = 0
            var framePosition: AVAudioFramePosition = 0
            
            while sampleIndex < sampleCount && framePosition < AVAudioFramePosition(frameCount) {
                audioFile.framePosition = framePosition
                try audioFile.read(into: buffer)
                
                if let channelData = buffer.floatChannelData?[0], buffer.frameLength > 0 {
                    maxValues[sampleIndex] = abs(channelData[0])
                    sampleIndex += 1
                }
                
                framePosition += AVAudioFramePosition(stride)
            }
            
            if let maxSample = maxValues.max(), maxSample > 0 {
                return maxValues.map { $0 / maxSample }
            }
            return maxValues
        } catch {
            print("Error reading audio file: \(error)")
            return []
        }
    }
}

class AudioPlayerManager: ObservableObject {
    private var audioPlayer: AVAudioPlayer?
    private var timer: Timer?
    @Published var isPlaying = false
    @Published var currentTime: TimeInterval = 0
    @Published var duration: TimeInterval = 0
    @Published var waveformSamples: [Float] = []
    @Published var isLoadingWaveform = false
    
    func loadAudio(from url: URL) {
        do {
            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.prepareToPlay()
            duration = audioPlayer?.duration ?? 0
            isLoadingWaveform = true
            
            Task {
                let samples = await WaveformGenerator.generateWaveformSamples(from: url)
                await MainActor.run {
                    self.waveformSamples = samples
                    self.isLoadingWaveform = false
                }
            }
        } catch {
            print("Error loading audio: \(error.localizedDescription)")
        }
    }
    
    func play() {
        audioPlayer?.play()
        isPlaying = true
        startTimer()
    }
    
    func pause() {
        audioPlayer?.pause()
        isPlaying = false
        stopTimer()
    }
    
    func seek(to time: TimeInterval) {
        audioPlayer?.currentTime = time
        currentTime = time
    }
    
    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.currentTime = self.audioPlayer?.currentTime ?? 0
            if self.currentTime >= self.duration {
                self.pause()
                self.seek(to: 0)
            }
        }
    }
    
    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
    
    deinit {
        stopTimer()
    }
}

struct WaveformView: View {
    let samples: [Float]
    let currentTime: TimeInterval
    let duration: TimeInterval
    let isLoading: Bool
    var onSeek: (Double) -> Void
    @State private var isHovering = false
    @State private var hoverLocation: CGFloat = 0
    
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                if isLoading {
                    HStack(spacing: 10) {
                        InkBusyDots()
                        Text("Generating waveform...").inkNote()
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    bars
                    
                    if isHovering {
                        Rectangle()
                            .fill(Ink.ink)
                            .frame(width: 2)
                            .offset(x: hoverLocation - 1)
                        
                        Text(formatTime(duration * progress(at: hoverLocation, in: geometry.size.width)))
                            .ink(13, .bold, line: 18)
                            .monospacedDigit()
                            .foregroundStyle(Ink.onInk)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Ink.ink)
                            .fixedSize()
                            .position(x: max(24, min(hoverLocation, geometry.size.width - 24)), y: -14)
                    }
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if !isLoading {
                            hoverLocation = max(0, min(value.location.x, geometry.size.width))
                            onSeek(progress(at: value.location.x, in: geometry.size.width) * duration)
                        }
                    }
            )
            .onHover { hovering in
                if !isLoading { isHovering = hovering }
            }
            .onContinuousHover { phase in
                if !isLoading {
                    if case .active(let location) = phase {
                        hoverLocation = max(0, min(location.x, geometry.size.width))
                    }
                }
            }
        }
        .frame(height: 38)
        .accessibilityElement()
        .accessibilityLabel("Position")
        .accessibilityValue("\(formatTime(currentTime)) of \(formatTime(duration))")
        .accessibilityAdjustableAction { direction in
            onSeek(max(0, min(duration, currentTime + (direction == .increment ? 5 : -5))))
        }
    }
    
    /// As many bars as fit, each as high as the loudest sample it stands for. What was played is pink.
    private var bars: some View {
        Canvas { context, size in
            let pitch: CGFloat = 7.1
            let count = min(samples.count, Int(size.width / pitch))
            for index in 0..<max(0, count) {
                let loudest = samples[(index * samples.count / count)..<((index + 1) * samples.count / count)].max() ?? 0
                let height = max(4, CGFloat(loudest) * size.height)
                let isPlayed = duration > 0 && (Double(index) + 0.5) / Double(count) <= currentTime / duration
                let bar = CGRect(x: CGFloat(index) * pitch, y: (size.height - height) / 2, width: 4, height: height)
                context.fill(Path(bar), with: .color(isPlayed ? Ink.hot : Ink.line))
            }
        }
    }
    
    private func progress(at x: CGFloat, in width: CGFloat) -> Double {
        width > 0 ? Double(max(0, min(1, x / width))) : 0
    }
    
    private func formatTime(_ time: TimeInterval) -> String {
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

struct AudioPlayerView: View {
    let url: URL
    @StateObject private var playerManager = AudioPlayerManager()
    @State private var isRetranscribing = false
    @State private var showRetranscribeSuccess = false
    @State private var showRetranscribeError = false
    @State private var errorMessage = ""
    @EnvironmentObject private var whisperState: WhisperState
    @Environment(\.modelContext) private var modelContext
    
    private var transcriptionService: AudioTranscriptionService {
        AudioTranscriptionService(modelContext: modelContext, whisperState: whisperState)
    }
    
    var body: some View {
        HStack(spacing: 12) {
            InkButton(icon: playerManager.isPlaying ? .pause : .play, name: playerManager.isPlaying ? "Pause" : "Play", kind: .filled) {
                if playerManager.isPlaying {
                    playerManager.pause()
                } else {
                    playerManager.play()
                }
            }
            
            WaveformView(
                samples: playerManager.waveformSamples,
                currentTime: playerManager.currentTime,
                duration: playerManager.duration,
                isLoading: playerManager.isLoadingWaveform,
                onSeek: { playerManager.seek(to: $0) }
            )
            
            Text("\(formatTime(playerManager.currentTime)) / \(formatTime(playerManager.duration))")
                .ink(14, .semibold, line: 20)
                .monospacedDigit()
                .fixedSize()
                .padding(.trailing, 6)
            
            Button(action: retranscribeAudio) {
                if isRetranscribing {
                    InkBusyDots(size: 4, spacing: 2)
                } else {
                    InkSymbol(showRetranscribeSuccess ? .tick : .redo, size: 16)
                }
            }
            .buttonStyle(InkButtonStyle(kind: .outlined, size: .medium, square: true))
            .disabled(isRetranscribing)
            .accessibilityLabel("Retranscribe this audio")
            .help("Retranscribe this audio")
            
            InkButton(icon: .folder, name: "Show in Finder", action: showInFinder)
        }
        .onAppear {
            playerManager.loadAudio(from: url)
        }
        .overlay(alignment: .leading) {
            if showRetranscribeSuccess {
                notice("Retranscription successful", icon: .tick, isGood: true)
            } else if showRetranscribeError {
                notice(errorMessage.isEmpty ? "Retranscription failed" : errorMessage, icon: .warning, isGood: false)
            }
        }
        .animation(.easeOut(duration: 0.15), value: showRetranscribeSuccess)
        .animation(.easeOut(duration: 0.15), value: showRetranscribeError)
    }
    
    /// Covers the waveform for a moment and tells how running it again went.
    private func notice(_ message: String, icon: InkIcon, isGood: Bool) -> some View {
        HStack(spacing: 9) {
            InkSymbol(icon, size: 18, weight: 2.4)
            Text(message).ink(15, .semibold, line: 20).lineLimit(2)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .foregroundStyle(isGood ? Ink.onGreen : Ink.ink)
        .background(isGood ? Ink.green : Ink.paper)
        .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
        // Next to the play button
        .padding(.leading, 48)
        .transition(.opacity)
    }
    
    private func formatTime(_ time: TimeInterval) -> String {
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
    
    private func showInFinder() {
        NSWorkspace.shared.selectFile(url.path, inFileViewerRootedAtPath: url.deletingLastPathComponent().path)
    }
    
    private func retranscribeAudio() {
        guard let currentTranscriptionModel = whisperState.currentTranscriptionModel else {
            errorMessage = "No transcription model selected"
            showRetranscribeError = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                withAnimation { showRetranscribeError = false }
            }
            return
        }
        
        isRetranscribing = true
        
        Task {
            do {
                let _ = try await transcriptionService.retranscribeAudio(from: url, using: currentTranscriptionModel)
                await MainActor.run {
                    isRetranscribing = false
                    showRetranscribeSuccess = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                        withAnimation { showRetranscribeSuccess = false }
                    }
                }
            } catch {
                await MainActor.run {
                    isRetranscribing = false
                    errorMessage = error.localizedDescription
                    showRetranscribeError = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                        withAnimation { showRetranscribeError = false }
                    }
                }
            }
        }
    }
} 