import AppKit
import os

/// Words that were heard wrong, and what the user made of them.
struct Correction: Equatable {
    let heard: String
    let meant: String
}

/// Finds out from the text of a field whether the user corrected a word of the pasted text.
struct CorrectionFinder {
    /// The text is left alone for this long before Mindmic asks about it.
    static let pause: TimeInterval = 2.5

    private let before: [Substring]
    private let pasted: Range<Int>
    private let isUnusual: (String) -> Bool
    private var last: String
    private var changedAt: Date?
    private var candidate: Correction?

    /// - Parameters:
    ///   - field: The whole text right after the paste.
    ///   - isUnusual: Whether a word is a name or a term, and not in every dictionary.
    init?(field: String, pasted: String, isUnusual: @escaping (String) -> Bool) {
        let pasted = pasted.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !pasted.isEmpty, let place = field.range(of: pasted, options: .backwards) else { return nil }
        before = Self.words(in: field)
        let first = Self.words(in: String(field[..<place.lowerBound])).count
        // A word can touch the text in front of it.
        self.pasted = first..<min(before.count, first + Self.words(in: pasted).count)
        self.isUnusual = isUnusual
        last = field
    }

    /// Takes in the text as it is now. Returns a correction once the user seems done with it.
    mutating func see(_ field: String, at time: Date) -> Correction? {
        if field != last {
            last = field
            changedAt = time
            let found = correction(in: field)
            // A chat message was sent, and the field is empty again.
            if found == nil, let candidate, field.count < candidate.meant.count { return candidate }
            candidate = found
            return nil
        }
        guard let changedAt, time.timeIntervalSince(changedAt) >= Self.pause else { return nil }
        return candidate
    }

    private func correction(in field: String) -> Correction? {
        let after = Self.words(in: field)
        var start = 0
        while start < before.count, start < after.count, before[start] == after[start] { start += 1 }
        var tail = 0
        while tail < before.count - start, tail < after.count - start, before[before.count - 1 - tail] == after[after.count - 1 - tail] { tail += 1 }
        let old = Array(before[start..<before.count - tail])
        let new = Array(after[start..<after.count - tail])
        guard !old.isEmpty, !new.isEmpty, old.count <= 300, new.count <= 300 else { return nil }

        var removed = Set<Int>(), inserted = Set<Int>()
        for change in new.difference(from: old) {
            switch change {
            case let .remove(offset, _, _): removed.insert(offset)
            case let .insert(offset, _, _): inserted.insert(offset)
            }
        }
        var i = 0, j = 0
        while i < old.count || j < new.count {
            let from = (i, j)
            while removed.contains(i) { i += 1 }
            while inserted.contains(j) { j += 1 }
            if from == (i, j) {
                i += 1
                j += 1
                continue
            }
            let place = (start + from.0)..<(start + i)
            guard !place.isEmpty, pasted.lowerBound <= place.lowerBound, place.upperBound <= pasted.upperBound else { continue }
            let startsSentence = place.lowerBound == 0 || before[place.lowerBound - 1].last.map { ".!?:…\"".contains($0) } == true
            if let found = Self.correction(from: old[from.0..<i], to: new[from.1..<j], startsSentence: startsSentence, isUnusual: isUnusual) { return found }
        }
        return nil
    }

    private static func correction(from old: ArraySlice<Substring>, to new: ArraySlice<Substring>, startsSentence: Bool, isUnusual: (String) -> Bool) -> Correction? {
        guard (1...3).contains(old.count), (1...3).contains(new.count) else { return nil }
        let heard = trim(old.joined(separator: " ")), meant = trim(new.joined(separator: " "))
        guard heard != meant, meant.count >= 2, meant.contains(where: \.isLetter), heard.contains(where: \.isLetter) else { return nil }
        // Another word altogether is a change of mind, not a correction.
        let a = plain(heard), b = plain(meant)
        guard !a.isEmpty, !b.isEmpty, distance(a, b) * 2 <= max(a.count, b.count) else { return nil }
        let words = meant.split(separator: " ").map { trim(String($0)) }
        // Many names are in every dictionary. In the middle of a sentence the capital gives them away.
        let isName = !startsSentence && words.contains { $0.first?.isUppercase == true }
        guard isName || words.contains(where: { hasInnerCapital($0) || isUnusual($0) }) else { return nil }
        return Correction(heard: heard, meant: meant)
    }

    private static func words(in text: String) -> [Substring] { text.split(whereSeparator: \.isWhitespace) }

    private static func trim(_ text: String) -> String {
        var text = text.trimmingCharacters(in: .punctuationCharacters.union(.whitespaces))
        if text.hasSuffix("'s") || text.hasSuffix("’s") { text.removeLast(2) }
        return text
    }

    private static func plain(_ text: String) -> [Character] { text.lowercased().filter { $0.isLetter || $0.isNumber }.map { $0 } }

    /// As in GitHub or iPhone.
    private static func hasInnerCapital(_ word: String) -> Bool { word.dropFirst().contains(where: \.isUppercase) && word.contains(where: \.isLowercase) }

    private static func distance(_ a: [Character], _ b: [Character]) -> Int {
        var row = Array(0...b.count)
        for i in 1...a.count {
            var corner = row[0]
            row[0] = i
            for j in 1...b.count {
                let next = min(row[j] + 1, row[j - 1] + 1, corner + (a[i - 1] == b[j - 1] ? 0 : 1))
                corner = row[j]
                row[j] = next
            }
        }
        return row[b.count]
    }
}

/// After a paste, looks at the same text field for a while and offers to remember a corrected word.
/// The text is only compared on this Mac, and never stored.
@MainActor
final class CorrectionWatcher {
    static let shared = CorrectionWatcher()
    nonisolated static let settingKey = "LearnFromCorrections"
    static var isOn: Bool { UserDefaults.standard.object(forKey: settingKey) as? Bool ?? true }

    private static let patience: TimeInterval = 60
    /// Reading a whole book every second would slow down the app it is in.
    private static let longestField = 50_000

    private let logger = Logger(subsystem: "com.rohitk.Mindmic", category: "CorrectionWatcher")
    private var task: Task<Void, Never>?

    func stop() {
        task?.cancel()
        task = nil
    }

    /// Call this once an app has taken the text.
    func watch(_ pasted: String) {
        stop()
        guard Self.isOn, let field = FocusedField.current() else { return }
        task = Task { [weak self, logger] in
            // The app needs a moment to show the text.
            var finder: CorrectionFinder?
            for _ in 0..<5 where finder == nil {
                try? await Task.sleep(for: .milliseconds(400))
                if Task.isCancelled { return }
                guard let text = field.text(upTo: Self.longestField) else { continue }
                finder = CorrectionFinder(field: text, pasted: pasted, isUnusual: Self.isUnusual)
            }
            guard var finder else {
                logger.notice("This app does not show its text, so corrections can't be noticed")
                return
            }
            let end = Date().addingTimeInterval(Self.patience)
            while Date() < end {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                guard let text = field.text(upTo: Self.longestField) else { return }
                if let correction = finder.see(text, at: Date()) {
                    self?.offer(correction)
                    return
                }
            }
        }
    }

    private func offer(_ correction: Correction) {
        guard LearnedWords.shouldOffer(correction) else { return }
        NotificationManager.shared.showNotification(
            title: "Remember \"\(correction.meant)\"?",
            type: .info,
            duration: 10,
            action: ("Remember", {
                let message = LearnedWords.remember(correction)
                // The notice closes first.
                DispatchQueue.main.async { NotificationManager.shared.showNotification(title: message, type: .success, duration: 4) }
            }),
            onDecline: { LearnedWords.decline(correction) }
        )
    }

    /// The Mac's own spelling dictionary does not know names and terms in small letters.
    static func isUnusual(_ word: String) -> Bool {
        NSSpellChecker.shared.checkSpelling(of: word.lowercased(), startingAt: 0).location != NSNotFound
    }
}

/// The text field the user is writing in, in any app.
struct FocusedField {
    private let element: AXUIElement

    static func current() -> FocusedField? {
        guard AXIsProcessTrusted(), let app = NSWorkspace.shared.frontmostApplication else { return nil }
        return current(in: app.processIdentifier)
    }

    static func current(in process: pid_t) -> FocusedField? {
        let app = AXUIElementCreateApplication(process)
        // An app that hangs must not hang Mindmic.
        AXUIElementSetMessagingTimeout(app, 0.3)
        guard let focused = value(kAXFocusedUIElementAttribute, of: app), CFGetTypeID(focused) == AXUIElementGetTypeID() else { return nil }
        let element = focused as! AXUIElement
        AXUIElementSetMessagingTimeout(element, 0.3)
        // Passwords are nobody's business.
        guard value(kAXSubroleAttribute, of: element) as? String != kAXSecureTextFieldSubrole else { return nil }
        return FocusedField(element: element)
    }

    func text(upTo length: Int) -> String? {
        if let count = Self.value(kAXNumberOfCharactersAttribute, of: element) as? Int, count > length { return nil }
        guard let text = Self.value(kAXValueAttribute, of: element) as? String, text.utf16.count <= length else { return nil }
        return text
    }

    var selectedText: String? { Self.value(kAXSelectedTextAttribute, of: element) as? String }

    /// The text on both sides of the cursor, or of what is selected.
    func textAroundCursor(length: Int = 300) -> (before: String, after: String)? {
        guard let value = Self.value(kAXSelectedTextRangeAttribute, of: element), CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var selection = CFRange()
        guard AXValueGetValue(value as! AXValue, .cfRange, &selection), selection.location >= 0, selection.length >= 0 else { return nil }
        let end = selection.location + selection.length
        let start = max(0, selection.location - length)

        if let count = Self.value(kAXNumberOfCharactersAttribute, of: element) as? Int, end <= count,
           let before = part(CFRange(location: start, length: selection.location - start)),
           let after = part(CFRange(location: end, length: min(length, count - end))) {
            return (before, after)
        }
        guard let text = text(upTo: 50_000) as NSString?, end <= text.length else { return nil }
        return (text.substring(with: NSRange(location: start, length: selection.location - start)),
                text.substring(with: NSRange(location: end, length: min(length, text.length - end))))
    }

    private func part(_ range: CFRange) -> String? {
        if range.length == 0 { return "" }
        var range = range
        guard let parameter = AXValueCreate(.cfRange, &range) else { return nil }
        var value: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(element, kAXStringForRangeParameterizedAttribute as CFString, parameter, &value) == .success else { return nil }
        return value as? String
    }

    private static func value(_ name: String, of element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }
}

/// Puts corrected words where Mindmic looks for them.
enum LearnedWords {
    private static let itemsKey = "CustomDictionaryItems"
    private static let replacementsKey = "wordReplacements"
    private static let replacementsOnKey = "IsWordReplacementEnabled"
    private static let declinedKey = "DeclinedCorrections"

    static func shouldOffer(_ correction: Correction, in defaults: UserDefaults = .standard) -> Bool {
        if defaults.stringArray(forKey: declinedKey)?.contains(correction.meant.lowercased()) == true { return false }
        let known = items(in: defaults).contains { $0.word == correction.meant }
        let replaced = replacements(in: defaults)[correction.heard.lowercased()] == correction.meant
        return !known && !replaced
    }

    static func decline(_ correction: Correction, in defaults: UserDefaults = .standard) {
        let declined = defaults.stringArray(forKey: declinedKey) ?? []
        defaults.set(Array((declined + [correction.meant.lowercased()]).suffix(200)), forKey: declinedKey)
    }

    /// - Returns: What Mindmic will do from now on, for the user.
    @MainActor
    static func remember(_ correction: Correction, in defaults: UserDefaults = .standard, isUnusual: (String) -> Bool = CorrectionWatcher.isUnusual) -> String {
        var words = items(in: defaults)
        if let index = words.firstIndex(where: { $0.word.lowercased() == correction.meant.lowercased() }) {
            words[index].word = correction.meant
        } else {
            words.insert(DictionaryItem(word: correction.meant), at: 0)
        }
        if let data = try? JSONEncoder().encode(words) { defaults.set(data, forKey: itemsKey) }

        // "cloud" must stay "cloud" elsewhere, but "cube ctl" can always become "kubectl".
        let heard = correction.heard.lowercased()
        // And "may" is not always the month, but "github" is always GitHub.
        let sameLetters = heard == correction.meant.lowercased()
        let isSpecific = sameLetters ? correction.meant.dropFirst().contains(where: \.isUppercase) || isUnusual(heard) : heard.contains(" ") || isUnusual(heard)
        var others = replacements(in: defaults)
        // Turning replacements on must not bring back old ones that the user turned off.
        let canReplace = defaults.bool(forKey: replacementsOnKey) || others.isEmpty
        var replaces = false
        if isSpecific, canReplace, !heard.contains(",") {
            others[heard] = correction.meant
            defaults.set(others, forKey: replacementsKey)
            defaults.set(true, forKey: replacementsOnKey)
            replaces = true
        }
        NotificationCenter.default.post(name: .dictionaryDidChange, object: nil)
        return replaces ? "Mindmic will write \"\(correction.meant)\" from now on." : "\"\(correction.meant)\" is in your dictionary now."
    }

    private static func items(in defaults: UserDefaults) -> [DictionaryItem] {
        defaults.data(forKey: itemsKey).flatMap { try? JSONDecoder().decode([DictionaryItem].self, from: $0) } ?? []
    }

    private static func replacements(in defaults: UserDefaults) -> [String: String] {
        defaults.dictionary(forKey: replacementsKey) as? [String: String] ?? [:]
    }
}

extension Notification.Name {
    /// Words were added from outside the Dictionary page.
    static let dictionaryDidChange = Notification.Name("dictionaryDidChange")
}
