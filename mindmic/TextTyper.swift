import AppKit
import Carbon

/// Types text key by key, for apps and remote computers that do not take a paste.
@MainActor
enum TextTyper {
    static let settingKey = "TypeInsteadOfPaste"

    enum Outcome { case typed, stopped, notAllowed }

    struct Key: Equatable {
        let code: CGKeyCode
        var flags: CGEventFlags = []
    }

    struct Stroke: Equatable {
        /// What a normal app gets, whatever its keyboard layout is.
        let text: String
        /// What a remote computer gets, which only sees the key.
        let key: Key
    }

    /// Stops when the user goes to another app, so nothing lands in the wrong place.
    static func type(_ text: String) async -> Outcome {
        guard AXIsProcessTrusted() else { return .notAllowed }
        let app = NSWorkspace.shared.frontmostApplication?.processIdentifier
        for stroke in strokes(for: text, keys: keysOfLayout()) {
            guard NSWorkspace.shared.frontmostApplication?.processIdentifier == app else { return .stopped }
            press(stroke)
            // Slow apps and remote connections drop keys that come all at once.
            try? await Task.sleep(for: .milliseconds(4))
        }
        return .typed
    }

    static func strokes(for text: String, keys: [Character: Key]) -> [Stroke] {
        text.replacingOccurrences(of: "\r\n", with: "\n").map { character in
            switch character {
            // With Shift, because Return alone sends the message in many apps.
            case "\n": Stroke(text: "\r", key: Key(code: CGKeyCode(kVK_Return), flags: .maskShift))
            case "\t": Stroke(text: "\t", key: Key(code: CGKeyCode(kVK_Tab)))
            default: Stroke(text: String(character), key: keys[character] ?? Key(code: 0))
            }
        }
    }

    /// Which key writes which character in the current keyboard layout.
    static func keysOfLayout() -> [Character: Key] {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return [:] }
        let data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        var keys: [Character: Key] = [:]
        data.withUnsafeBytes { bytes in
            guard let layout = bytes.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return }
            let modifiers: [(CGEventFlags, Int)] = [([], 0), (.maskShift, shiftKey), (.maskAlternate, optionKey), ([.maskShift, .maskAlternate], shiftKey | optionKey)]
            for (flags, carbon) in modifiers {
                for code in 0..<UInt16(51) {
                    var dead: UInt32 = 0
                    var length = 0
                    var characters = [UniChar](repeating: 0, count: 4)
                    let status = UCKeyTranslate(layout, code, UInt16(kUCKeyActionDown), UInt32(carbon >> 8) & 0xFF, UInt32(LMGetKbdType()), 0, &dead, 4, &length, &characters)
                    // A dead key only writes something together with the next one.
                    guard status == noErr, dead == 0, length > 0 else { continue }
                    let written = String(utf16CodeUnits: characters, count: length)
                    if written.count == 1, let character = written.first, keys[character] == nil {
                        keys[character] = Key(code: code, flags: flags)
                    }
                }
            }
        }
        return keys
    }

    private static func press(_ stroke: Stroke) {
        let source = CGEventSource(stateID: .hidSystemState)
        let shift = CGKeyCode(kVK_Shift)
        let hasShift = stroke.key.flags.contains(.maskShift)
        // Remote desktops follow the Shift key itself.
        if hasShift { post(CGEvent(keyboardEventSource: source, virtualKey: shift, keyDown: true), flags: .maskShift) }
        for isDown in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: stroke.key.code, keyDown: isDown)
            let units = Array(stroke.text.utf16)
            event?.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
            post(event, flags: stroke.key.flags)
        }
        if hasShift { post(CGEvent(keyboardEventSource: source, virtualKey: shift, keyDown: false), flags: []) }
    }

    private static func post(_ event: CGEvent?, flags: CGEventFlags) {
        event?.flags = flags
        event?.post(tap: .cghidEventTap)
    }
}
