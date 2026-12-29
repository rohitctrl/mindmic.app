import AppKit
import NaturalLanguage

/// Makes dictated words fit into the sentence they are put in: no capital in the middle of it, no full stop before
/// it goes on, and one space where a space belongs.
struct SentenceFit {
    static let settingKey = "FitIntoSentence"
    static var isOn: Bool { UserDefaults.standard.object(forKey: settingKey) as? Bool ?? true }

    /// Whether a word is also written in small letters. Names are not.
    var isKnownInSmallLetters: (_ word: String, _ language: String?) -> Bool = { word, language in
        NSSpellChecker.shared.checkSpelling(of: word.lowercased(), startingAt: 0, language: language, wrap: false, inSpellDocumentWithTag: 0, wordCount: nil).location == NSNotFound
    }
    /// Words the user wants written in a certain way.
    var ownWords: [String] = []

    func fit(_ text: String, before: String, after: String) -> String {
        guard let first = text.first, !first.isWhitespace else { return text }
        var result = text
        let line = before.split(separator: "\n", omittingEmptySubsequences: false).last ?? ""
        let next = after.prefix { !$0.isNewline }

        if let last = line.last(where: { !$0.isWhitespace }), last.isLetter || last.isNumber || ",;(".contains(last) {
            result = withoutCapital(result, context: line + " " + text)
        }
        if let last = line.last, !last.isWhitespace, last.isLetter || last.isNumber || ",;.!?)".contains(last),
           first.isLetter || first.isNumber, !Self.hasNoSpaces(last), !Self.hasNoSpaces(first) {
            result = " " + result
        }

        let goesOn = next.first { !$0.isWhitespace }
        if let goesOn, goesOn.isLowercase || ",;.:!?)".contains(goesOn) {
            let space = result.last == " " ? " " : ""
            var words = result.dropLast(space.count)
            if words.hasSuffix("."), !words.hasSuffix("..") { words.removeLast() }
            result = words + space
        }
        if let following = next.first, following.isWhitespace || ",;.:!?)".contains(following), result.last == " " {
            result.removeLast()
        }
        return result
    }

    private func withoutCapital(_ text: String, context: String) -> String {
        let word = text.prefix { $0.isLetter || $0 == "'" || $0 == "’" }
        let letters = word.prefix(while: \.isLetter)
        guard let first = letters.first, first.isUppercase, letters != "I", !letters.dropFirst().contains(where: \.isUppercase),
              !ownWords.contains(where: { $0.hasPrefix(letters) }) else { return text }
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(context)
        let language = recognizer.dominantLanguage?.rawValue
        if language == "de" {
            // The spelling dictionary also takes "haus", and a noun must keep its capital.
            guard Self.smallGermanWords.contains(letters.lowercased()) else { return text }
        } else {
            guard isKnownInSmallLetters(String(letters), language) else { return text }
        }
        return first.lowercased() + text.dropFirst()
    }

    /// Without "sie" and "ihr", which are also polite forms with a capital.
    private static let smallGermanWords = Set("""
        aber als also am an auch auf aus bei beim bin bis bist da dabei dafür damit dann daran darauf darum das dass davon dazu dein deine dem den denn der des \
        deshalb die dies diese diesem diesen dieser dieses doch dort du durch ein eine einem einen einer eines er es etwas für ganz gegen genau gerade gerne \
        gestern habe haben hat hatte hatten heute hier hinter ich ihm ihn im immer in ins ist ja jede jeden jeder jedes jetzt kann kein keine können könnte man \
        manchmal mehr mein meine mich mir mit morgen muss müssen nach nachdem natürlich neben nicht nichts noch nun nur ob obwohl oder ohne schon sehr sein seine \
        seit sich sind so sobald soll sollte sondern sonst statt trotzdem über um und uns unser unsere unter viel viele vielleicht vom von vor war waren warum was \
        weil welche wenn wer werden wie wieder will wir wird wo wurde würde zu zum zur zwar zwischen
        """.split(whereSeparator: \.isWhitespace).map(String.init))

    /// Chinese, Japanese and Thai are written without spaces between words.
    private static func hasNoSpaces(_ character: Character) -> Bool {
        character.unicodeScalars.contains { (0x0E00...0x0E7F).contains($0.value) || (0x2E80...0x9FFF).contains($0.value) || (0xF900...0xFAFF).contains($0.value) || (0xFF00...0xFFEF).contains($0.value) || $0.value >= 0x20000 && $0.value < 0x30000 }
    }

    /// Fits the text into the field the user is writing in. Stays the same where Mindmic can't read the field.
    static func fit(_ text: String) -> String {
        guard isOn, let around = FocusedField.current()?.textAroundCursor() else { return text }
        return SentenceFit(ownWords: DictionaryContextService.shared.customWords).fit(text, before: around.before, after: around.after)
    }
}
