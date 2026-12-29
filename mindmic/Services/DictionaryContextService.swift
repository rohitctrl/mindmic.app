import Foundation
import SwiftUI

class DictionaryContextService {
    static let shared = DictionaryContextService()
    
    private init() {}
    
    private let predefinedWords = "Mindmic, chatGPT, GPT-4o, GPT-5-mini, Kimi-K2, GLM V4.5, Claude, Claude 4 sonnet, Claude opus, ultrathink, Vibe-coding, groq, cerebras, gpt-oss-120B, deepseek, gemini-2.5, Veo 3, elevenlabs, Kyutai"
    
    func getDictionaryContext() -> String {
        var allWords: [String] = []
        
        allWords.append(predefinedWords)
        
        let customWords = customWords
        if !customWords.isEmpty {
            allWords.append(customWords.joined(separator: ", "))
        }
        
        let wordsText = allWords.joined(separator: ", ")
        return "Important Vocabulary: \(wordsText)"
    }

    /// The words the user added.
    var customWords: [String] {
        guard let data = UserDefaults.standard.data(forKey: "CustomDictionaryItems"),
              let items = try? JSONDecoder().decode([DictionaryItem].self, from: data) else { return [] }
        return items.map(\.word)
    }
}
