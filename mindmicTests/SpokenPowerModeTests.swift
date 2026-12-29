import Foundation
import Testing
@testable import mindmic

@Suite("Power modes by voice, and commands")
struct SpokenPowerModeTests {
    private func mode(_ name: String, _ words: [String], isEnabled: Bool = true) -> PowerModeConfig {
        var config = PowerModeConfig(name: name, emoji: "✏️", isAIEnhancementEnabled: false, isEnabled: isEnabled)
        config.triggerWords = words
        return config
    }

    @Test func theWordsAtTheStartChooseThePowerMode() {
        let modes = [mode("Notes", ["note"]), mode("Work", ["note for work", " "]), mode("Off", ["mail"], isEnabled: false), mode("None", [])]
        func match(_ text: String) -> [String]? {
            PowerModeManager.spokenMatch(in: text, among: modes).map { [$0.config.name, $0.text] }
        }
        #expect(match("Note, buy milk.") == ["Notes", "Buy milk."])
        #expect(match("Note for work: call Anna.") == ["Work", "Call Anna."])
        #expect(match("Note.") == ["Notes", ""])
        #expect(match("Notebooks are nice.") == nil)
        #expect(match("Please write a note.") == nil)
        #expect(match("Mail Anna.") == nil)
    }

    @Test func oldPowerModesStillLoad() throws {
        let old = #"{"id":"6F9619FF-8B86-D011-B42D-00CF4FC964FF","name":"Old","emoji":"💼","isAIEnhancementEnabled":false,"useScreenCapture":false}"#
        let config = try JSONDecoder().decode(PowerModeConfig.self, from: Data(old.utf8))
        #expect(config.triggerWords.isEmpty)
        #expect(config.command == nil)
        var new = config
        new.triggerWords = ["note"]
        new.command = "cat"
        new.pastesCommandOutput = true
        let copy = try JSONDecoder().decode(PowerModeConfig.self, from: JSONEncoder().encode(new))
        #expect(copy.triggerWords == ["note"])
        #expect(copy.command == "cat")
        #expect(copy.pastesCommandOutput)
    }

    private func run(_ command: String, with text: String, limit: TimeInterval = 20, isApproved: Bool = true) async throws -> String {
        let name = "command-tests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        if isApproved { TranscriptCommand.approve(command, in: defaults) }
        return try await TranscriptCommand(command: command, limit: limit).run(with: text, in: defaults)
    }

    @Test func aCommandGetsTheWords() async throws {
        #expect(try await run("tr a-z A-Z", with: "hello über") == "HELLO üBER")
        #expect(try await run("printf %s \"$MINDMIC_TRANSCRIPT\"", with: "from the environment") == "from the environment")
        // Words are never run themselves.
        #expect(try await run("cat", with: "$(echo no); `echo no` \"") == "$(echo no); `echo no` \"")
    }

    @Test func aCommandCanIgnoreItsInputAndPrintALot() async throws {
        let long = String(repeating: "word ", count: 100_000)
        #expect(try await run("true", with: long) == "")
        #expect(try await run("cat; cat /dev/null", with: long).count == 499_999)
    }

    @Test func problemsAreReported() async {
        await #expect(throws: TranscriptCommand.Failure.failed("no such thing")) { try await run("echo first >&2; echo no such thing >&2; exit 3", with: "") }
        await #expect(throws: TranscriptCommand.Failure.tookTooLong) { try await run("sleep 30", with: "", limit: 1) }
    }

    @Test func anImportedCommandDoesNotRun() async {
        await #expect(throws: TranscriptCommand.Failure.notApproved) { try await run("true", with: "", isApproved: false) }
    }
}
