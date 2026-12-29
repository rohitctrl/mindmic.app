import FluidAudio
import Foundation
import os

/// The words heard so far. Older ones are settled and stay as they are, the newest may still change.
struct LiveTranscript: Equatable {
    /// The model hears at most 15 seconds at once. Beyond this, the older part is settled.
    static let longest: TimeInterval = 11
    /// The newest words often change when more is heard.
    static let unsettled: TimeInterval = 3

    private(set) var settled = ""
    private(set) var latest = ""
    /// Where in the recording the part begins that is still listened to.
    private(set) var start: TimeInterval = 0

    var text: String { [settled, latest].filter { !$0.isEmpty }.joined(separator: " ") }

    /// Takes in what was heard in the `length` seconds from `start` on. The word times count from `start`.
    mutating func hear(_ heard: [WordTiming], length: TimeInterval) {
        let words = withoutRepeat(heard)
        latest = Self.join(words)
        guard length >= Self.longest else { return }

        let end = length - Self.unsettled
        guard let next = words.firstIndex(where: { $0.endTime > end }) else {
            // Only silence since the last word.
            settle(words, upTo: end)
            return
        }
        guard next > 0 else {
            // One sound without an end. Let it go, or the part would get too long to listen to.
            if words[0].startTime > 0.5 {
                settle([], upTo: words[0].startTime - 0.25)
                latest = Self.join(words)
            } else {
                settle(words, upTo: length)
            }
            return
        }
        // Cuts in the longest pause, so no word is cut in half, and not too early, or little is gained.
        let first = min(next, max(1, words.firstIndex { $0.startTime > end / 2 } ?? next))
        let cut = (first...next).max { pause(before: $0, in: words) < pause(before: $1, in: words) } ?? next
        settle(Array(words[..<cut]), upTo: (words[cut - 1].endTime + words[cut].startTime) / 2)
        latest = Self.join(Array(words[cut...]))
    }

    /// The last settled word can be heard again when the cut was close to it.
    private func withoutRepeat(_ words: [WordTiming]) -> [WordTiming] {
        func plain(_ word: some StringProtocol) -> String { word.lowercased().trimmingCharacters(in: .punctuationCharacters) }
        guard let first = words.first, first.startTime < 0.3, let last = settled.split(separator: " ").last,
              plain(first.word) == plain(last) else { return words }
        return Array(words.dropFirst())
    }

    private func pause(before index: Int, in words: [WordTiming]) -> TimeInterval {
        words[index].startTime - words[index - 1].endTime
    }

    private mutating func settle(_ words: [WordTiming], upTo time: TimeInterval) {
        settled = [settled, Self.join(words)].filter { !$0.isEmpty }.joined(separator: " ")
        latest = ""
        start += time
    }

    private static func join(_ words: [WordTiming]) -> String { words.map(\.word).joined(separator: " ") }

    /// The end of the text, from a whole word on.
    static func tail(of text: String, length: Int) -> String {
        guard text.count > length else { return text }
        let end = text.suffix(length)
        guard let space = end.firstIndex(of: " ") else { return "…" + end }
        return "… " + end[end.index(after: space)...]
    }
}

/// A recording that is still being written: 16 bit mono at 16 kHz.
struct GrowingRecording {
    static let rate = 16_000.0
    let url: URL

    /// Everything from this moment on, or nil if nothing can be read yet.
    func samples(from time: TimeInterval) -> [Float]? {
        guard let file = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? file.close() }
        guard let head = try? file.read(upToCount: 16_384), let first = Self.firstSample(in: head) else { return nil }
        let offset = UInt64(first + Int(time * Self.rate) * 2)
        guard let size = try? file.seekToEnd(), offset <= size, (try? file.seek(toOffset: offset)) != nil,
              let data = try? file.readToEnd() else { return nil }
        return data.withUnsafeBytes { bytes in
            (0..<bytes.count / 2).map { Float(Int16(littleEndian: bytes.loadUnaligned(fromByteOffset: $0 * 2, as: Int16.self))) / 32_768 }
        }
    }

    /// The sound comes after other parts of varying size. Their sizes are known, that of the sound only at the end.
    static func firstSample(in head: Data) -> Int? {
        let head = [UInt8](head)
        guard head.count >= 12, head[0..<4].elementsEqual("RIFF".utf8) else { return nil }
        var place = 12
        while place + 8 <= head.count {
            if head[place..<place + 4].elementsEqual("data".utf8) { return place + 8 }
            let size = (0..<4).reduce(0) { $0 | Int(head[place + 4 + $1]) << (8 * $1) }
            place += 8 + size + size % 2
        }
        return nil
    }
}

/// Shows the words while the user is still speaking. Only a preview: what gets pasted is transcribed from the whole recording afterwards.
@MainActor
final class LiveTranscriber: ObservableObject {
    static let settingKey = "ShowLiveText"
    static var isOn: Bool { UserDefaults.standard.object(forKey: settingKey) as? Bool ?? true }

    @Published private(set) var text = ""

    private let logger = Logger(subsystem: "com.rohitk.Mindmic", category: "LiveTranscriber")
    private var task: Task<Void, Never>?

    /// - Parameter listen: Finds the words in a piece of sound.
    func start(url: URL, listen: @escaping ([Float]) async throws -> [WordTiming]) {
        stop()
        guard Self.isOn else { return }
        let recording = GrowingRecording(url: url)
        task = Task { [weak self, logger] in
            var transcript = LiveTranscript()
            var heard = 0
            var passes = 0
            let began = Date()
            while !Task.isCancelled {
                let start = transcript.start
                let samples = await Task.detached(priority: .userInitiated) { recording.samples(from: start) }.value
                if let samples {
                    // Half a second of new sound, and enough of it to make out a word.
                    if samples.count >= 16_000, samples.count - heard >= 8_000 {
                        heard = samples.count
                        do {
                            let words = try await listen(samples)
                            if Task.isCancelled { return }
                            transcript.hear(words, length: Double(samples.count) / GrowingRecording.rate)
                            if transcript.start != start { heard = 0 }
                            self?.text = transcript.text
                            passes += 1
                            if passes == 1 { logger.notice("First live words after \(Date().timeIntervalSince(began), privacy: .public) s") }
                        } catch {
                            logger.error("Live text stopped: \(error.localizedDescription, privacy: .public)")
                            return
                        }
                    }
                } else if start > 0 {
                    // Another microphone was plugged in, and the recording began again.
                    transcript = LiveTranscript()
                    heard = 0
                }
                try? await Task.sleep(for: .milliseconds(300))
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
        if !text.isEmpty { text = "" }
    }
}
