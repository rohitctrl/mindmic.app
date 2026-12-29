import FluidAudio
import Testing
@testable import mindmic

@Suite("Parakeet models")
struct ParakeetModelTests {
    @Test func everyParakeetModelLoadsItsOwnFiles() {
        #expect(AsrModelVersion(modelNamed: "parakeet-ultra") == .ultra)
        #expect(AsrModelVersion(modelNamed: "parakeet-tdt-0.6b-v2") == .v2)
        #expect(AsrModelVersion(modelNamed: "parakeet-tdt-0.6b-v3") == .v3)
        let models = PredefinedModels.models.compactMap { $0 as? ParakeetModel }
        #expect(Set(models.map { AsrModels.defaultCacheDirectory(for: AsrModelVersion(modelNamed: $0.name)) }).count == models.count)
    }
}
