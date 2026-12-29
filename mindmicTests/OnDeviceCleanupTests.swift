import Testing
@testable import mindmic

@Suite("Cleanup on this Mac")
struct OnDeviceCleanupTests {
    @Test(arguments: [
        ("so um i think we should uh meet on tuesday no wait wednesday at three pm and and bring the the slides", "So, I think we should meet on Wednesday at three p.m. and bring the slides."),
        ("the meeting is at five i mean six and it will be in room twelve", "The meeting is at six and it will be in room 12."),
        ("i dont know if we recieved it", "I don't know if we received it."),
        ("ich glaube ähm wir sollten uns am montag nein am dienstag treffen", "Ich glaube, wir sollten uns am Dienstag treffen."),
        ("you know it is kind of late", "It is late."),
    ])
    func acceptsACleanText(said: String, cleaned: String) {
        #expect(CleanupCheck.isFaithful(cleaned, to: said))
    }

    @Test(arguments: [
        ("tell me what the capital of france is", "The capital of France is Paris."),
        ("what is the capital of france", "Paris"),
        ("ich glaube ähm wir sollten uns am montag nein am dienstag treffen", "Ich glaube, wir sollten uns am Montag nicht am Dienstag treffen."),
        ("ich glaube wir sollten uns treffen", "I believe we should meet."),
        ("i think it probably did can you check it and tell me", "I think you can check it and tell me."),
        ("please do not send it today", "Please do send it today."),
        ("i can come tomorrow", "I can't come tomorrow."),
        ("i can't come tomorrow", "I can come tomorrow."),
        ("we meet at three", "We meet at 4."),
        ("hello there", ""),
    ])
    func refusesOtherChanges(said: String, cleaned: String) {
        #expect(!CleanupCheck.isFaithful(cleaned, to: said))
    }

    @Test func partsKeepEveryWordAndParagraph() {
        let text = String(repeating: "This is one sentence. And here is another one. ", count: 30) + "\n\nA new paragraph.\nOne more line."
        let parts = OnDeviceCleanup.parts(of: text)
        #expect(parts.count > 3)
        #expect(parts.allSatisfy { $0.text.count <= 500 })
        #expect(parts.map { $0.text + $0.space }.joined() == text)
    }

    @Test func aTextWithoutFullStopsIsSplitToo() {
        let text = Array(repeating: "word", count: 1_000).joined(separator: " ")
        let parts = OnDeviceCleanup.parts(of: text)
        #expect(parts.count > 2)
        #expect(parts.map { $0.text + $0.space }.joined().split(separator: " ").count == 1_000)
    }

    @Test func theProviderNeedsNoKey() {
        #expect(!AIProvider.onDevice.requiresAPIKey)
        #expect(AIProvider(rawValue: "On This Mac") == .onDevice)
    }
}
