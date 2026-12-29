import AppKit
import Testing
@testable import mindmic

/// These use a clipboard of their own, never the real one.
@Suite("Pasting")
struct PasteTests {
    private let board = NSPasteboard(name: .init("mindmic.tests.\(UUID().uuidString)"))
    private let rich = NSPasteboard.PasteboardType.rtf

    private func session(_ text: String = "hello", keepsText: Bool = false) -> PasteSession {
        PasteSession(text: text, pasteboard: board, keepsText: keepsText, previous: PasteSession.contents(of: board))
    }

    private func put(_ text: String) {
        board.clearContents()
        board.setString(text, forType: .string)
    }

    @Test func noticesWhenTheTextIsTaken() {
        let paste = session()
        paste.begin()
        #expect(paste.takenAt == nil)
        #expect(board.string(forType: .string) == "hello")
        #expect(paste.takenAt != nil)
    }

    @Test func aPasteThatWorkedGivesTheClipboardBack() {
        put("before")
        let paste = session()
        paste.begin()
        #expect(board.string(forType: .string) == "hello")
        paste.finish(.pasted)
        #expect(board.string(forType: .string) == "before")
    }

    @Test(arguments: [PasteOutcome.notTaken, .notAllowed])
    func aPasteThatFailedLeavesTheWords(_ outcome: PasteOutcome) {
        put("before")
        let paste = session()
        paste.begin()
        paste.finish(outcome)
        #expect(board.string(forType: .string) == "hello")
        #expect(board.types?.contains(PasteSession.transient) == false)
    }

    @Test func givesBackEveryItemInEveryFormat() {
        let first = NSPasteboardItem(), second = NSPasteboardItem()
        first.setString("one", forType: .string)
        first.setData(Data("rich".utf8), forType: rich)
        second.setString("two", forType: .string)
        board.clearContents()
        board.writeObjects([first, second])
        let paste = session()
        paste.begin()
        paste.finish(.pasted)
        let items = board.pasteboardItems ?? []
        #expect(items.map { $0.string(forType: .string) } == ["one", "two"])
        #expect(items.first?.data(forType: rich) == Data("rich".utf8))
    }

    @Test(arguments: [PasteOutcome.pasted, .notTaken])
    func neverReplacesSomethingCopiedSince(_ outcome: PasteOutcome) {
        put("before")
        let paste = session()
        paste.begin()
        put("copied meanwhile")
        #expect(!paste.ownsClipboard)
        paste.finish(outcome)
        #expect(board.string(forType: .string) == "copied meanwhile")
    }

    @Test func keepsTheTextWhenAskedTo() {
        put("before")
        let paste = session(keepsText: true)
        paste.begin()
        #expect(board.types?.contains(PasteSession.transient) == false)
        paste.finish(.pasted)
        #expect(board.string(forType: .string) == "hello")
    }

    @Test func waitsBeforeDeciding() {
        #expect(PasteSession.outcome(elapsed: 0.1, sinceTaken: 0.05) == nil)
        #expect(PasteSession.outcome(elapsed: 0.5, sinceTaken: 0.4) == nil)
        #expect(PasteSession.outcome(elapsed: 0.7, sinceTaken: 0.4) == .pasted)
        #expect(PasteSession.outcome(elapsed: 2.0, sinceTaken: 0.1) == nil)
        #expect(PasteSession.outcome(elapsed: 2.4, sinceTaken: nil) == nil)
        #expect(PasteSession.outcome(elapsed: 2.6, sinceTaken: nil) == .notTaken)
    }

    @Test func saysWhereTheWordsAre() {
        #expect(CursorPaster.notice(for: .pasted, onClipboard: true) == nil)
        #expect(CursorPaster.notice(for: .notTaken, onClipboard: true)?.contains("clipboard") == true)
        #expect(CursorPaster.notice(for: .notTaken, onClipboard: false)?.contains("History") == true)
    }
}
