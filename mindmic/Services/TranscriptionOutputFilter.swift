import Foundation
import os

/// The words that are taken out of every transcript.
enum FillerWords {
    static let settingKey = "FillerWords"
    static let isOnKey = "RemoveFillerWords"
    static let standard = "uh, um, uhm, umm, uhh, uhhh, ah, eh, hmm, hm, mmm, mm, mh, ha, ehh"

    static var active: [String] {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: isOnKey) as? Bool ?? true else { return [] }
        return words(in: defaults.string(forKey: settingKey) ?? standard)
    }

    /// Longer ones first, so "you know" goes before "you".
    static func words(in list: String) -> [String] {
        list.components(separatedBy: CharacterSet(charactersIn: ",\n"))
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .sorted { $0.count > $1.count }
    }
}

struct TranscriptionOutputFilter {
    private static let logger = Logger(subsystem: "com.rohitk.Mindmic", category: "TranscriptionOutputFilter")
    
    private static let hallucinationPatterns = [
        #"\[.*?\]"#,     // []
        #"\(.*?\)"#,     // ()
        #"\{.*?\}"#      // {}
    ]

    static func filter(_ text: String, fillerWords: [String] = FillerWords.active) -> String {
        logger.notice("🧹 Filtering hallucinations and filler words")
        var filteredText = text

        // Remove <TAG>...</TAG> blocks
        let tagBlockPattern = #"<([A-Za-z][A-Za-z0-9:_-]*)[^>]*>[\s\S]*?</\1>"#
        if let regex = try? NSRegularExpression(pattern: tagBlockPattern) {
            let range = NSRange(filteredText.startIndex..., in: filteredText)
            filteredText = regex.stringByReplacingMatches(in: filteredText, options: [], range: range, withTemplate: "")
        }

        // Remove bracketed hallucinations
        for pattern in hallucinationPatterns {
            if let regex = try? NSRegularExpression(pattern: pattern) {
                let range = NSRange(filteredText.startIndex..., in: filteredText)
                filteredText = regex.stringByReplacingMatches(in: filteredText, options: [], range: range, withTemplate: "")
            }
        }

        // Remove filler words
        for fillerWord in fillerWords {
            // Not \\b, which would never match next to a sign such as an apostrophe at the end.
            let pattern = "(?<![\\p{L}\\p{N}])\(NSRegularExpression.escapedPattern(for: fillerWord))(?![\\p{L}\\p{N}])[,.]?"
            if let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) {
                let range = NSRange(filteredText.startIndex..., in: filteredText)
                filteredText = regex.stringByReplacingMatches(in: filteredText, options: [], range: range, withTemplate: "")
            }
        }

        // Clean whitespace
        filteredText = filteredText.replacingOccurrences(of: #"\s{2,}"#, with: " ", options: .regularExpression)
        filteredText = filteredText.trimmingCharacters(in: .whitespacesAndNewlines)

        // Log results
        if filteredText != text {
            logger.notice("✅ Removed hallucinations and filler words")
        } else {
            logger.notice("✅ No hallucinations or filler words found")
        }

        return filteredText
    }
} 
