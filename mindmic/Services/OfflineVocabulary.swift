import FluidAudio
import Foundation
import os

/// Corrects the user's dictionary words in what Parakeet heard, on this Mac and without AI enhancement.
///
/// A second, small model listens to the same audio for just those words. Where one of them fits the sound
/// better than what was written, it takes its place. If anything goes wrong, the text stays as it was.
actor OfflineVocabulary {
    static let shared = OfflineVocabulary()

    private let logger = Logger(subsystem: "com.rohitk.Mindmic", category: "OfflineVocabulary")
    private var models: CtcModels?
    private var session: (words: [String], value: VocabularyBoostingSession)?

    /// Loads what is needed ahead of time. Never downloads anything.
    func prepare() async {
        _ = await currentSession()
    }

    func correct(_ text: String, tokenTimings: [TokenTiming], audio: [Float]) async -> String {
        guard !text.isEmpty, !tokenTimings.isEmpty, let session = await currentSession() else { return text }
        guard let output = await session.rescore(text: text, tokenTimings: tokenTimings, audioSamples: audio), output.wasModified else { return text }
        let corrected = output.text.trimmingCharacters(in: .whitespacesAndNewlines)
        return corrected.isEmpty ? text : corrected
    }

    /// Gives the memory back.
    func release() {
        models = nil
        session = nil
    }

    private func currentSession() async -> VocabularyBoostingSession? {
        let words = DictionaryContextService.shared.customWords
        guard !words.isEmpty, OfflineWordsModel.isInstalled else {
            release()
            return nil
        }
        if let session, session.words == words { return session.value }
        do {
            let loaded: CtcModels
            if let models { loaded = models } else { loaded = try await CtcModels.loadDirect(from: OfflineWordsModel.directory) }
            models = loaded
            let vocabulary = CustomVocabularyContext(terms: words.map { CustomVocabularyTerm(text: $0) })
            let value = try await VocabularyBoostingSession(vocabulary: vocabulary, ctcModels: loaded)
            session = (words, value)
            return value
        } catch {
            logger.error("Could not get the dictionary words ready: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }
}

/// The download behind `OfflineVocabulary`. It only starts when the user asks for it.
@MainActor
final class OfflineWordsModel: ObservableObject {
    enum State: Equatable {
        case missing
        case downloading(Double)
        case installed
        case failed
    }

    static let shared = OfflineWordsModel()

    @Published private(set) var state: State

    private let logger = Logger(subsystem: "com.rohitk.Mindmic", category: "OfflineWordsModel")

    init() {
        state = Self.isInstalled ? .installed : .missing
    }

    nonisolated static var directory: URL { CtcModels.defaultCacheDirectory() }

    nonisolated static var isInstalled: Bool { isComplete(directory) }

    /// The word list comes in a separate file, which the library does not check for.
    nonisolated static func isComplete(_ directory: URL) -> Bool {
        CtcModels.modelsExist(at: directory)
            && FileManager.default.fileExists(atPath: directory.appendingPathComponent("tokenizer.json").path)
    }

    func download() async {
        if case .downloading = state { return }
        state = .downloading(0)
        do {
            try await ModelHub.download(.parakeetCtc110m, to: Self.directory.deletingLastPathComponent()) { progress in
                let part = WhisperState.downloadedPart(of: progress)
                Task { @MainActor in
                    guard case .downloading(let shown) = self.state, part > shown else { return }
                    self.state = .downloading(part)
                }
            }
            state = Self.isInstalled ? .installed : .failed
        } catch {
            logger.error("Download failed: \(error.localizedDescription, privacy: .public)")
            state = .failed
        }
    }

    func remove() async {
        await OfflineVocabulary.shared.release()
        try? FileManager.default.removeItem(at: Self.directory)
        state = Self.isInstalled ? .installed : .missing
    }
}
