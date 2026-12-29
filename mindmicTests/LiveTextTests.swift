import FluidAudio
import Foundation
import Testing
@testable import mindmic

@Suite("Live text")
struct LiveTextTests {
    /// One word per half second, each 0.4 seconds long, with a longer pause before the given ones.
    private func words(_ text: String, from start: Double = 0, pauseBefore: Set<String> = []) -> [WordTiming] {
        var time = start
        return text.split(separator: " ").map(String.init).map { word in
            if pauseBefore.contains(word) { time += 0.6 }
            defer { time += 0.5 }
            return WordTiming(word: word, startTime: time, endTime: time + 0.4)
        }
    }

    @Test func newWordsReplaceOldGuesses() {
        var live = LiveTranscript()
        live.hear(words("good mourning"), length: 1)
        live.hear(words("good morning everyone"), length: 1.5)
        #expect(live.text == "good morning everyone")
        #expect(live.start == 0)
    }

    @Test func aLongPartIsCutInTheLongestPause() {
        let many = (1...21).map { "w\($0)" }.joined(separator: " ")
        var live = LiveTranscript()
        live.hear(words(many, pauseBefore: ["w10"]), length: 11.5)
        #expect(live.settled == (1...9).map { "w\($0)" }.joined(separator: " "))
        #expect(live.text == many)
        // w9 ends at 4.4 and w10 starts at 5.1.
        #expect(abs(live.start - 4.75) < 0.01)

        live.hear(words("w10 w11 changed"), length: 2)
        #expect(live.text.hasSuffix("w9 w10 w11 changed"))
    }

    @Test func aWordHeardAgainAfterTheCutIsShownOnce() {
        var live = LiveTranscript()
        live.hear(words((1...21).map { "w\($0)" }.joined(separator: " "), pauseBefore: ["w10"]), length: 11.5)
        live.hear(words("W9, w10 w11"), length: 2)
        #expect(live.text.hasSuffix("w8 w9 w10 w11"))
    }

    @Test func silenceNeverPilesUp() {
        var live = LiveTranscript()
        live.hear(words("hello there"), length: 12)
        #expect(live.text == "hello there")
        #expect(live.start == 9)
        for _ in 0..<20 { live.hear([], length: 12) }
        #expect(live.text == "hello there")
        #expect(live.start == 9 + 20 * 9)
    }

    @Test func oneEndlessSoundNeverPilesUp() {
        var live = LiveTranscript()
        live.hear([WordTiming(word: "ah", startTime: 0.1, endTime: 11.9)], length: 12)
        #expect(live.start == 12)
        #expect(live.text == "ah")
        live.hear([WordTiming(word: "ah", startTime: 6, endTime: 11.9)], length: 12)
        #expect(live.start == 17.75)
        #expect(live.text == "ah ah")
    }

    @Test func showsTheEndFromAWholeWordOn() {
        #expect(LiveTranscript.tail(of: "short", length: 10) == "short")
        #expect(LiveTranscript.tail(of: "one two three four", length: 11) == "… three four")
    }

    @Test func readsARecordingThatIsStillBeingWritten() throws {
        func number(_ value: Int) -> [UInt8] { (0..<4).map { UInt8(value >> (8 * $0) & 255) } }
        // Like the files macOS writes: filler before the sound, and no size for the sound yet.
        var file = Data("RIFF".utf8) + number(0) + Data("WAVE".utf8)
        file += Data("fmt ".utf8) + number(16) + Data(count: 16)
        file += Data("FLLR".utf8) + number(4_000) + Data(count: 4_000)
        file += Data("data".utf8) + number(0)
        let begin = file.count
        #expect(GrowingRecording.firstSample(in: file) == begin)
        #expect(GrowingRecording.firstSample(in: file.prefix(100)) == nil)
        #expect(GrowingRecording.firstSample(in: Data("nothing like it at all".utf8)) == nil)

        for value in 0..<16_000 { file += [UInt8(value & 255), UInt8(value >> 8)] }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).wav")
        defer { try? FileManager.default.removeItem(at: url) }
        // Cut in the middle of a sample.
        try (file + [7]).write(to: url)
        let recording = GrowingRecording(url: url)
        #expect(recording.samples(from: 0)?.count == 16_000)
        #expect(recording.samples(from: 0.5)?.count == 8_000)
        #expect(recording.samples(from: 0.5)?.first == Float(8_000) / 32_768)
        #expect(recording.samples(from: 5) == nil)
    }
}
