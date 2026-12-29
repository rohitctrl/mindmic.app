import Foundation

extension WhisperState {
    var usableModels: [any TranscriptionModel] {
        allAvailableModels.filter { model in
            switch model.provider {
            case .local:
                return availableModels.contains { $0.name == model.name }
            case .parakeet:
                return isParakeetModelDownloaded(named: model.name)
            case .nativeApple:
                if #available(macOS 26, *) {
                    return true
                } else {
                    return false
                }
            case .groq:
                return APIKeyStore.shared.key(for: "GROQ") != nil
            case .elevenLabs:
                return APIKeyStore.shared.key(for: "ElevenLabs") != nil
            case .deepgram:
                return APIKeyStore.shared.key(for: "Deepgram") != nil
            case .mistral:
                return APIKeyStore.shared.key(for: "Mistral") != nil
            case .gemini:
                return APIKeyStore.shared.key(for: "Gemini") != nil
            case .custom:
                // Custom models are always usable since they contain their own API keys
                return true
            }
        }
    }
} 
