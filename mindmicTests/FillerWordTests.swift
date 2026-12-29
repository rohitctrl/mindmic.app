import Testing
@testable import mindmic

@Suite("Filler words")
struct FillerWordTests {
    @Test func fillerWordsAreTakenOut() {
        let standard = FillerWords.words(in: FillerWords.standard)
        #expect(TranscriptionOutputFilter.filter("Um, I think uh we go. Hmm.", fillerWords: standard) == "I think we go.")
        #expect(TranscriptionOutputFilter.filter("The umbrella and the ham", fillerWords: standard) == "The umbrella and the ham")
    }

    @Test func theUserCanChangeTheFillerWords() {
        let own = FillerWords.words(in: " you, you know,, ähm \n also")
        #expect(own == ["you know", "also", "you", "ähm"])
        #expect(TranscriptionOutputFilter.filter("Well, you know, um das ist ähm gut", fillerWords: own) == "Well, um das ist gut")
        #expect(TranscriptionOutputFilter.filter("Um, hello", fillerWords: []) == "Um, hello")
    }
}
