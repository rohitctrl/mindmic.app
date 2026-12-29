import AppKit
import os

/// What came of a paste.
enum PasteOutcome: Equatable {
    /// An app took the text.
    case pasted
    /// The shortcut was sent, but no app asked for the text.
    case notTaken
    /// macOS did not let Mindmic press the shortcut.
    case notAllowed
}

/// One paste: puts the text on the clipboard, notices whether an app takes it, and only then gives the clipboard back.
///
/// The text is promised instead of written. macOS asks for it at the moment an app reads it, which is
/// the one sign of a working paste that does not depend on what the app tells Accessibility.
final class PasteSession: NSObject, NSPasteboardItemDataProvider {
    typealias Contents = [[NSPasteboard.PasteboardType: Data]]

    /// Asks clipboard managers not to keep text that is only passing through.
    static let transient = NSPasteboard.PasteboardType("org.nspasteboard.TransientType")

    /// Slow apps get this long to ask for the text.
    static let patience: TimeInterval = 2.5
    /// The clipboard is never given back sooner than this after the shortcut.
    static let shortest: TimeInterval = 0.6
    /// Some apps read the text more than once.
    static let afterTaken: TimeInterval = 0.3

    let text: String
    let previous: Contents
    private(set) var takenAt: Date?

    private let pasteboard: NSPasteboard
    private let keepsText: Bool
    private var ownCount = 0

    init(text: String, pasteboard: NSPasteboard, keepsText: Bool, previous: Contents) {
        self.text = text
        self.pasteboard = pasteboard
        self.keepsText = keepsText
        self.previous = previous
    }

    /// Whether the clipboard still holds this text, and not something copied since.
    var ownsClipboard: Bool { pasteboard.changeCount == ownCount }

    func begin() {
        let item = NSPasteboardItem()
        item.setDataProvider(self, forTypes: [.string])
        if keepsText {
            pasteboard.clearContents()
        } else {
            item.setData(Data(), forType: Self.transient)
            // Not for Universal Clipboard, which would fetch the text and look like a paste.
            pasteboard.prepareForNewContents(with: .currentHostOnly)
        }
        pasteboard.writeObjects([item])
        ownCount = pasteboard.changeCount
    }

    func pasteboard(_ pasteboard: NSPasteboard?, item: NSPasteboardItem, provideDataForType type: NSPasteboard.PasteboardType) {
        item.setString(text, forType: type)
        if takenAt == nil { takenAt = Date() }
    }

    /// Nil while it is too early to tell.
    static func outcome(elapsed: TimeInterval, sinceTaken: TimeInterval?) -> PasteOutcome? {
        if let sinceTaken {
            return elapsed >= shortest && sinceTaken >= afterTaken ? .pasted : nil
        }
        return elapsed >= patience ? .notTaken : nil
    }

    /// Leaves the clipboard as it should be. Never touches anything copied in the meantime.
    func finish(_ outcome: PasteOutcome) {
        guard ownsClipboard else { return }
        if outcome == .pasted, !keepsText, !previous.isEmpty {
            Self.write(previous, to: pasteboard)
        } else {
            // The words themselves, no longer a promise, so they stay when Mindmic quits.
            pasteboard.clearContents()
            pasteboard.setString(text, forType: .string)
        }
        ownCount = pasteboard.changeCount
    }

    static func contents(of pasteboard: NSPasteboard) -> Contents {
        (pasteboard.pasteboardItems ?? []).compactMap { item in
            var data: [NSPasteboard.PasteboardType: Data] = [:]
            for type in item.types { data[type] = item.data(forType: type) }
            return data.isEmpty ? nil : data
        }
    }

    private static func write(_ contents: Contents, to pasteboard: NSPasteboard) {
        let items = contents.map { saved in
            let item = NSPasteboardItem()
            for (type, data) in saved { item.setData(data, forType: type) }
            return item
        }
        pasteboard.clearContents()
        pasteboard.writeObjects(items)
    }
}

class CursorPaster {
    private static let logger = Logger(subsystem: "com.rohitk.Mindmic", category: "CursorPaster")
    private static var current: (session: PasteSession, task: Task<Void, Never>)?

    /// Pastes into the app in front. If that fails, the words stay on the clipboard and a notice says so.
    /// - Parameter onPasted: Runs once an app has taken the text, and not at all if none does.
    static func pasteAtCursor(_ text: String, onPasted: (@MainActor () -> Void)? = nil) {
        Task { @MainActor in
            if UserDefaults.standard.bool(forKey: TextTyper.settingKey) {
                await type(text, onTyped: onPasted)
            } else {
                paste(text, onPasted: onPasted)
            }
        }
    }

    @MainActor
    private static func type(_ text: String, onTyped: (@MainActor () -> Void)?) async {
        switch await TextTyper.type(text) {
        case .typed:
            onTyped?()
        case .stopped:
            NotificationManager.shared.showNotification(title: "Typing stopped because you went to another app. Your words are in History.", type: .warning, duration: 8)
        case .notAllowed:
            _ = ClipboardManager.copyToClipboard(text)
            notifyNotAllowed(notice(for: .notAllowed, onClipboard: true) ?? "")
        }
    }

    @MainActor
    private static func notifyNotAllowed(_ title: String) {
        NotificationManager.shared.showNotification(title: title, type: .warning, duration: 8, onTap: {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
        })
    }

    @MainActor
    private static func paste(_ text: String, onPasted: (@MainActor () -> Void)?) {
        let pasteboard = NSPasteboard.general
        let keepsText = UserDefaults.standard.bool(forKey: "preserveTranscriptInClipboard")

        // A second paste while the first still holds the clipboard gives back what was there before both.
        let previous: PasteSession.Contents
        if let running = current, running.session.ownsClipboard {
            previous = running.session.previous
        } else {
            previous = keepsText ? [] : PasteSession.contents(of: pasteboard)
        }
        current?.task.cancel()

        let session = PasteSession(text: text, pasteboard: pasteboard, keepsText: keepsText, previous: previous)
        session.begin()
        let start = Date()

        let sent = UserDefaults.standard.bool(forKey: "UseAppleScriptPaste") ? pasteUsingAppleScript() : pasteUsingCommandV()
        guard sent else {
            current = nil
            end(session, .notAllowed)
            return
        }

        let task = Task { @MainActor in
            var pending = onPasted
            while !Task.isCancelled {
                let sinceTaken = session.takenAt.map { Date().timeIntervalSince($0) }
                if let sinceTaken, sinceTaken >= 0.2 {
                    pending?()
                    pending = nil
                }
                if let outcome = PasteSession.outcome(elapsed: Date().timeIntervalSince(start), sinceTaken: sinceTaken) {
                    current = nil
                    end(session, outcome)
                    return
                }
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
        current = (session, task)
    }

    @MainActor
    private static func end(_ session: PasteSession, _ outcome: PasteOutcome) {
        let stillOurs = session.ownsClipboard
        session.finish(outcome)
        guard let notice = notice(for: outcome, onClipboard: stillOurs) else { return }
        logger.notice("Paste failed: \(String(describing: outcome), privacy: .public)")
        if outcome == .notAllowed {
            notifyNotAllowed(notice)
        } else {
            NotificationManager.shared.showNotification(title: notice, type: .warning, duration: 8)
        }
    }

    static func notice(for outcome: PasteOutcome, onClipboard: Bool) -> String? {
        let place = onClipboard ? "Your words are on the clipboard." : "Your words are in History."
        switch outcome {
        case .pasted: return nil
        case .notTaken: return "Nothing took the paste. \(place)"
        case .notAllowed: return "Mindmic is not allowed to paste. \(place) Click to allow it."
        }
    }

    private static func pasteUsingAppleScript() -> Bool {
        guard AXIsProcessTrusted() else {
            return false
        }
        
        let script = """
        tell application "System Events"
            keystroke "v" using command down
        end tell
        """
        
        var error: NSDictionary?
        if let scriptObject = NSAppleScript(source: script) {
            _ = scriptObject.executeAndReturnError(&error)
            return error == nil
        }
        return false
    }
    
    private static func pasteUsingCommandV() -> Bool {
        guard AXIsProcessTrusted() else {
            return false
        }
        
        let source = CGEventSource(stateID: .hidSystemState)
        
        let cmdDown = CGEvent(keyboardEventSource: source, virtualKey: 0x37, keyDown: true)
        let vDown = CGEvent(keyboardEventSource: source, virtualKey: 0x09, keyDown: true)
        let vUp = CGEvent(keyboardEventSource: source, virtualKey: 0x09, keyDown: false)
        let cmdUp = CGEvent(keyboardEventSource: source, virtualKey: 0x37, keyDown: false)
        
        cmdDown?.flags = .maskCommand
        vDown?.flags = .maskCommand
        vUp?.flags = .maskCommand
        
        cmdDown?.post(tap: .cghidEventTap)
        vDown?.post(tap: .cghidEventTap)
        vUp?.post(tap: .cghidEventTap)
        cmdUp?.post(tap: .cghidEventTap)
        return true
    }

    // Simulate pressing the Return / Enter key
    static func pressEnter() {
        guard AXIsProcessTrusted() else { return }
        let source = CGEventSource(stateID: .hidSystemState)
        let enterDown = CGEvent(keyboardEventSource: source, virtualKey: 0x24, keyDown: true)
        let enterUp = CGEvent(keyboardEventSource: source, virtualKey: 0x24, keyDown: false)
        enterDown?.post(tap: .cghidEventTap)
        enterUp?.post(tap: .cghidEventTap)
    }
}
