import Foundation
import Testing
@testable import mindmic

private final class MemoryVault: KeyVault {
    var items: [String: String] = [:]
    var refusesWrites = false
    /// Says it saved, but hands back something else.
    var garbles = false
    var reads = 0

    func read(_ account: String) throws -> String? {
        reads += 1
        return garbles ? items[account].map { _ in "garbled" } : items[account]
    }
    func write(_ value: String, for account: String) throws {
        if refusesWrites { throw KeychainError(status: -25308) }
        items[account] = value
    }
    func remove(_ account: String) throws { items[account] = nil }
}

@Suite("API keys")
struct APIKeyTests {
    private let vault = MemoryVault()
    private let settings = UserDefaults(suiteName: "mindmic.tests.\(UUID().uuidString)")!
    private var store: APIKeyStore { APIKeyStore(vault: vault, settings: settings) }

    @Test func aSavedKeyMovesOutOfTheSettings() {
        settings.set("test-key", forKey: "OpenRouterAPIKey")
        let store = store
        store.moveKeysOutOfSettings()
        #expect(vault.items == ["OpenRouter": "test-key"])
        #expect(settings.object(forKey: "OpenRouterAPIKey") == nil)
        #expect(store.key(for: "OpenRouter") == "test-key")
    }

    @Test(arguments: [true, false])
    func aKeyIsNeverLostWhenTheKeychainFails(_ refuses: Bool) {
        settings.set("test-key", forKey: "OpenRouterAPIKey")
        vault.refusesWrites = refuses
        vault.garbles = !refuses
        let store = store
        store.moveKeysOutOfSettings()
        #expect(settings.string(forKey: "OpenRouterAPIKey") == "test-key")
        #expect(store.key(for: "OpenRouter") == "test-key")
    }

    @Test func movingTwiceChangesNothing() {
        settings.set("test-key", forKey: "GROQAPIKey")
        store.moveKeysOutOfSettings()
        store.moveKeysOutOfSettings()
        #expect(store.key(for: "GROQ") == "test-key")
    }

    @Test func aNewKeyGoesOnlyToTheKeychain() {
        #expect(store.set("test-key", for: "Gemini"))
        #expect(vault.items["Gemini"] == "test-key")
        #expect(settings.object(forKey: "GeminiAPIKey") == nil)
    }

    @Test func aRefusedKeyStillWorksAndTheUserIsTold() {
        vault.refusesWrites = true
        let store = store
        var told = 0
        store.onKeychainRefusal = { told += 1 }
        #expect(!store.set("test-key", for: "Gemini"))
        #expect(store.key(for: "Gemini") == "test-key")
        #expect(self.store.key(for: "Gemini") == "test-key")
        #expect(told == 1)
    }

    @Test func withoutAnAppleTeamKeysStayInTheSettings() {
        settings.set("test-key", forKey: "OpenRouterAPIKey")
        let store = APIKeyStore(vault: nil, settings: settings)
        var told = 0
        store.onKeychainRefusal = { told += 1 }
        store.moveKeysOutOfSettings()
        #expect(store.key(for: "OpenRouter") == "test-key")
        #expect(store.set("new-key", for: "OpenRouter"))
        #expect(settings.string(forKey: "OpenRouterAPIKey") == "new-key")
        #expect(told == 0)
        store.remove("OpenRouter")
        #expect(settings.object(forKey: "OpenRouterAPIKey") == nil)
    }

    @Test func removingForgetsTheKeyEverywhere() {
        settings.set("old", forKey: "MistralAPIKey")
        vault.items["Mistral"] = "test-key"
        let store = store
        store.remove("Mistral")
        #expect(store.key(for: "Mistral") == nil)
        #expect(self.store.key(for: "Mistral") == nil)
    }

    @Test func asksTheKeychainOnlyOnce() {
        let store = store
        for _ in 0..<5 { #expect(store.key(for: "OpenAI") == nil) }
        #expect(vault.reads == 1)
    }

    private func model(_ key: String, id: UUID = UUID()) -> CustomCloudModel {
        CustomCloudModel(id: id, name: "own", displayName: "Own", description: "", apiEndpoint: "https://example.com", apiKey: key, modelName: "own-1", isMultilingual: true)
    }

    @Test func customModelsAreSavedWithoutTheirKey() throws {
        let text = String(decoding: try JSONEncoder().encode([model("test-key")]), as: UTF8.self)
        #expect(!text.contains("test-key"))
        #expect(!text.contains("apiKey"))
    }

    @Test func keysOfOldCustomModelsMoveToo() throws {
        let own = model("")
        var saved = try JSONSerialization.jsonObject(with: JSONEncoder().encode(own)) as! [String: Any]
        saved["apiKey"] = "test-key"
        settings.set(try JSONSerialization.data(withJSONObject: [saved]), forKey: "customCloudModels")

        let manager = CustomModelManager(userDefaults: settings, keys: store)
        #expect(manager.customModels.first?.apiKey == "test-key")
        #expect(vault.items[APIKeyStore.account(forCustomModel: own.id)] == "test-key")
        let left = String(decoding: settings.data(forKey: "customCloudModels")!, as: UTF8.self)
        #expect(!left.contains("test-key"))

        // After the next start the key comes from the Keychain.
        #expect(CustomModelManager(userDefaults: settings, keys: store).customModels.first?.apiKey == "test-key")
    }

    @Test func anImportKeepsKeysOfTheSameModelsAndDropsTheRest() {
        let kept = model("kept-key"), dropped = model("dropped-key")
        let manager = CustomModelManager(userDefaults: settings, keys: store)
        manager.addCustomModel(kept)
        manager.addCustomModel(dropped)
        manager.replaceAll(with: [kept.with(apiKey: "")])
        #expect(manager.customModels.map(\.apiKey) == ["kept-key"])
        #expect(Array(vault.items.values) == ["kept-key"])
    }
}

@Suite("Offline dictionary words")
struct OfflineWordsTests {
    @Test func aHalfFinishedDownloadDoesNotCount() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        for bundle in ["MelSpectrogram.mlmodelc", "AudioEncoder.mlmodelc"] {
            try FileManager.default.createDirectory(at: folder.appendingPathComponent(bundle), withIntermediateDirectories: true)
        }
        try Data().write(to: folder.appendingPathComponent("vocab.json"))
        #expect(!OfflineWordsModel.isComplete(folder))
        try Data().write(to: folder.appendingPathComponent("tokenizer.json"))
        #expect(OfflineWordsModel.isComplete(folder))
    }

    @Test func withoutTheModelTheTextStaysAsItWas() async {
        #expect(await OfflineVocabulary.shared.correct("hello there", tokenTimings: [], audio: [0]) == "hello there")
    }
}
