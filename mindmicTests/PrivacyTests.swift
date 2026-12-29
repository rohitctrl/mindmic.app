import SwiftData
import Testing
@testable import mindmic

@Suite("Reading the screen")
@MainActor
struct ScreenReadingTests {
    /// Counts how often the screen would be read, and reads nothing.
    private final class CountingCapture: ScreenCaptureService {
        var count = 0

        override func captureAndExtractText() async -> String? {
            count += 1
            return "text"
        }
    }

    @Test("Only while Context Awareness is on", arguments: [(false, 0), (true, 1)])
    func onlyWhenAllowed(isOn: Bool, reads: Int) async throws {
        let container = try ModelContainer(for: Transcription.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let capture = CountingCapture()
        let service = AIEnhancementService(modelContext: container.mainContext, screenCaptureService: capture)
        let before = service.useScreenCaptureContext
        defer { service.useScreenCaptureContext = before }
        service.useScreenCaptureContext = isOn
        await service.captureScreenContext()
        #expect(capture.count == reads)
    }
}
