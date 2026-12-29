import Foundation
import Testing
@testable import mindmic

@Suite("Learning from corrections")
@MainActor
struct CorrectionTests {
    private let unusual: Set<String> = ["kubectl", "anna", "rohit", "claude", "supabase"]

    private func result(_ field: String, pasted: String, then steps: [String]) -> Correction? {
        guard var finder = CorrectionFinder(field: field, pasted: pasted, isUnusual: { unusual.contains($0.lowercased()) }) else { return nil }
        var time = Date(timeIntervalSince1970: 0)
        for step in steps {
            time += 1
            if let found = finder.see(step, at: time) { return found }
        }
        return finder.see(steps.last ?? field, at: time + 3)
    }

    @Test func noticesACorrectedWord() {
        let found = result("Hi, run cube ctl now. ", pasted: "run cube ctl now. ", then: ["Hi, run now. ", "Hi, run kube now. ", "Hi, run kubectl now. "])
        #expect(found == Correction(heard: "cube ctl", meant: "kubectl"))
    }

    @Test func punctuationIsNotPartOfTheWord() {
        #expect(result("Ask Cloud, please.", pasted: "Ask Cloud, please.", then: ["Ask Claude, please."]) == Correction(heard: "Cloud", meant: "Claude"))
        #expect(result("This is Anne's.", pasted: "This is Anne's.", then: ["This is Anna's."]) == Correction(heard: "Anne", meant: "Anna"))
    }

    @Test func capitalsInsideAWordCount() {
        #expect(result("push to github today", pasted: "push to github today", then: ["push to GitHub today"]) == Correction(heard: "github", meant: "GitHub"))
    }

    @Test func aNameInMidSentenceCounts() {
        #expect(result("tell john about it", pasted: "tell john about it", then: ["tell Joan about it"]) == Correction(heard: "john", meant: "Joan"))
        #expect(result("It rains. There house is wet", pasted: "It rains. There house is wet", then: ["It rains. Their house is wet"]) == nil)
    }

    @Test func waitsUntilTheUserIsDone() {
        var finder = CorrectionFinder(field: "ask cloud", pasted: "ask cloud", isUnusual: { unusual.contains($0.lowercased()) })!
        let start = Date()
        #expect(finder.see("ask claude", at: start) == nil)
        #expect(finder.see("ask claude", at: start + 1) == nil)
        #expect(finder.see("ask claude", at: start + 2.5) != nil)
    }

    @Test func aSentMessageStillCounts() {
        var finder = CorrectionFinder(field: "ask cloud", pasted: "ask cloud", isUnusual: { unusual.contains($0.lowercased()) })!
        let start = Date()
        #expect(finder.see("ask claude", at: start) == nil)
        #expect(finder.see("", at: start + 1) == Correction(heard: "cloud", meant: "claude"))
    }

    @Test(arguments: [
        "i went there yesterday",
        "i went home yesterday and",
        "i went Rohit yesterday",
        "",
        "i went yesterday",
        "something else was written here instead of it",
    ])
    func otherEditsAreNotCorrections(after: String) {
        #expect(result("i went their yesterday", pasted: "i went their yesterday", then: [after]) == nil)
    }

    @Test func textAroundThePasteIsLeftAlone() {
        #expect(result("ask cloud. it rains", pasted: "it rains", then: ["ask claude. it rains"]) == nil)
        #expect(CorrectionFinder(field: "nothing of it", pasted: "it rains", isUnusual: { _ in true }) == nil)
    }

    private func settings() -> UserDefaults {
        let name = "correction-tests-\(UUID().uuidString)"
        return UserDefaults(suiteName: name)!
    }

    private func remember(_ heard: String, _ meant: String, in defaults: UserDefaults) {
        _ = LearnedWords.remember(Correction(heard: heard, meant: meant), in: defaults) { !["cloud", "cube"].contains($0) }
    }

    @Test func remembersTheWord() {
        let defaults = settings()
        let correction = Correction(heard: "cube ctl", meant: "kubectl")
        #expect(LearnedWords.shouldOffer(correction, in: defaults))
        remember("cube ctl", "kubectl", in: defaults)
        #expect(!LearnedWords.shouldOffer(correction, in: defaults))
        #expect(defaults.dictionary(forKey: "wordReplacements") as? [String: String] == ["cube ctl": "kubectl"])
        #expect(defaults.bool(forKey: "IsWordReplacementEnabled"))
    }

    @Test func anOrdinaryWordIsNeverReplacedEverywhere() {
        let defaults = settings()
        remember("cloud", "Claude", in: defaults)
        #expect(defaults.dictionary(forKey: "wordReplacements") == nil)
        #expect(!LearnedWords.shouldOffer(Correction(heard: "cloud", meant: "Claude"), in: defaults))
    }

    @Test func capitalsAreOnlyForcedOnClearCases() {
        let defaults = settings()
        _ = LearnedWords.remember(Correction(heard: "may", meant: "May"), in: defaults) { _ in false }
        #expect(defaults.dictionary(forKey: "wordReplacements") == nil)
        _ = LearnedWords.remember(Correction(heard: "Github", meant: "GitHub"), in: defaults) { _ in false }
        #expect(defaults.dictionary(forKey: "wordReplacements") as? [String: String] == ["github": "GitHub"])
    }

    @Test func replacementsThatAreOffStayOff() {
        let defaults = settings()
        defaults.set(["a": "b"], forKey: "wordReplacements")
        remember("cube ctl", "kubectl", in: defaults)
        #expect(!defaults.bool(forKey: "IsWordReplacementEnabled"))
        #expect(defaults.dictionary(forKey: "wordReplacements") as? [String: String] == ["a": "b"])
    }

    @Test func aDeclinedWordIsNotOfferedAgain() {
        let defaults = settings()
        let correction = Correction(heard: "cloud", meant: "Claude")
        LearnedWords.decline(correction, in: defaults)
        #expect(!LearnedWords.shouldOffer(correction, in: defaults))
    }
}
