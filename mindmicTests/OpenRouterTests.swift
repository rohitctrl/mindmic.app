import Foundation
import Testing
@testable import mindmic

@Suite("OpenRouter")
struct OpenRouterTests {
    @Test("The key is checked by itself, without a model that may cost credits")
    func keyCheck() {
        let request = AIService.openRouterKeyRequest("test-key")
        #expect(request.url?.absoluteString == "https://openrouter.ai/api/v1/key")
        #expect(request.httpMethod == "GET")
        #expect(request.httpBody == nil)
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer test-key")
    }

    @Test("Loading the models keeps the default if OpenRouter still has it")
    func keepsDefault() {
        let standard = AIProvider.openRouter.defaultModel
        #expect(AIService.replacement(for: standard, in: ["a/first", standard]) == nil)
        #expect(AIService.replacement(for: "b/chosen", in: ["a/first", "b/chosen"]) == nil)
        #expect(AIService.replacement(for: standard, in: ["b/second", "a/first"]) == "a/first")
        #expect(AIService.replacement(for: standard, in: []) == nil)
    }
}
