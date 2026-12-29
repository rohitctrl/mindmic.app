import Foundation
import Testing
@testable import mindmic

/// The app has to carry its license and the notices of the work it includes.
struct LegalTests {
    @Test func theWholeLicenseShipsWithTheApp() {
        let text = LegalDocument.license.paragraphs().joined(separator: "\n")
        #expect(text.contains("Copyright (C) 2025-2026 Rohit Kumar"))
        #expect(text.contains("Copyright (C) 2024-2025 Prakash Joshi and contributors"))
        #expect(text.contains("has modified it since"))
        #expect(text.contains("GNU GENERAL PUBLIC LICENSE"))
        #expect(text.contains("END OF TERMS AND CONDITIONS"))
    }

    @Test(arguments: ["whisper.cpp", "FluidAudio", "KeyboardShortcuts", "LaunchAtLogin", "MediaRemoteAdapter", "Sparkle", "Zip", "Bricolage Grotesque", "Silero VAD", "Parakeet TDT", "Parakeet CTC"])
    func everythingIncludedIsNamed(_ name: String) {
        #expect(LegalDocument.thirdParty.paragraphs().contains { $0.contains(name) })
    }
}
