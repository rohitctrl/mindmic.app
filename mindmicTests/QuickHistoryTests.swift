import AppKit
import SwiftData
import Testing
@testable import mindmic

@Suite("Quick History", .serialized)
@MainActor
final class QuickHistoryTests {
    /// A context does not keep its container.
    private var container: ModelContainer?

    private func context(_ entries: [Transcription]) throws -> ModelContext {
        let container = try ModelContainer(for: Transcription.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        for (index, entry) in entries.enumerated() {
            entry.timestamp = Date(timeIntervalSince1970: Double(index))
            container.mainContext.insert(entry)
        }
        try container.mainContext.save()
        self.container = container
        return container.mainContext
    }

    private func done(_ text: String, enhanced: String? = nil) -> Transcription {
        Transcription(text: text, duration: 1, enhancedText: enhanced, transcriptionStatus: .completed)
    }

    @Test func showsWhatCanBePasted() throws {
        let old = done("from an older version")
        old.transcriptionStatus = nil
        let model = QuickHistoryModel(context: try context([
            old,
            done("um hello", enhanced: "Hello."),
            Transcription(text: "Transcription Failed: no model", duration: 1, transcriptionStatus: .failed),
            Transcription(text: "", duration: 1),
            Transcription(text: "a file", duration: 1, audioFileURL: "file:///Recordings/transcribed_1.wav"),
            done("  \n"),
            done("my words", enhanced: "Enhancement failed: no internet"),
        ]))
        #expect(model.entries.map(QuickHistoryModel.text) == ["my words", "a file", "Hello.", "from an older version"])
    }

    @Test func searchesBothTexts() throws {
        let model = QuickHistoryModel(context: try context([done("um hello", enhanced: "Hello."), done("the café"), done("another")]))
        model.move(2)
        model.search = " Cafe "
        #expect(model.entries.map(\.text) == ["the café"])
        #expect(model.highlighted == 0)
        model.search = "um"
        #expect(model.entries.map(\.text) == ["um hello"])
        model.search = "nowhere"
        #expect(model.entries.isEmpty)
        model.move(1)
        #expect(model.chosen == nil)
    }

    @Test func movingStopsAtTheEnds() throws {
        let model = QuickHistoryModel(context: try context([done("one"), done("two"), done("three")]))
        model.move(-1)
        #expect(model.chosen?.text == "three")
        model.move(5)
        #expect(model.chosen?.text == "one")
    }

    @Test func returnPastesTheHighlightedEntry() throws {
        let history = QuickHistory.shared
        let normal = history.paste
        defer { history.paste = normal }
        var pasted: [String] = []
        history.paste = { pasted.append($0) }
        let context = try context([done("older"), done("newer")])
        history.toggle(context: context)
        let panel = try #require(history.panel)
        #expect(panel.canBecomeKey)
        #expect(panel.styleMask.contains(.nonactivatingPanel))
        let model = QuickHistoryModel(context: context)
        func press(_ code: UInt16) throws -> Bool {
            let event = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: panel.windowNumber, context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: code))
            return history.handle(event, panel: panel, model: model)
        }
        #expect(try press(125))
        #expect(try press(0) == false)
        #expect(try press(36))
        #expect(pasted == ["older"])
        #expect(history.panel == nil)
    }
}
