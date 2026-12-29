import Testing
@testable import mindmic

@Suite("Fit into the sentence")
@MainActor
struct SentenceFitTests {
    private func fit(_ text: String, _ before: String, _ after: String = "", own: [String] = []) -> String {
        SentenceFit(ownWords: own).fit(text, before: before, after: after)
    }

    @Test func aNewSentenceStaysAsItIs() {
        for before in ["", "Hello there. ", "Really? ", "A line\n", "- ", "$ ", "Note: ", "1. "] {
            #expect(fit("The house is big. ", before) == "The house is big. ")
        }
    }

    @Test func noCapitalInTheMiddle() {
        #expect(fit("The house is big. ", "I think that ") == "the house is big. ")
        #expect(fit("But not today.", "Yes, ") == "but not today.")
    }

    @Test func namesKeepTheirCapital() {
        #expect(fit("Anna is here.", "I think that ") == "Anna is here.")
        #expect(fit("I am here.", "I think that ") == "I am here.")
        #expect(fit("I'm here.", "I think that ") == "I'm here.")
        #expect(fit("NASA is here.", "I think that ") == "NASA is here.")
        #expect(fit("Monday works.", "I think that ") == "Monday works.")
        #expect(fit("Notion is open.", "I think that ", own: ["Notion"]) == "Notion is open.")
    }

    @Test func germanNounsKeepTheirCapital() {
        #expect(fit("Haus ist groß.", "Ich glaube, dass das ") == "Haus ist groß.")
        #expect(fit("Aber heute nicht.", "Ich komme gerne vorbei, ") == "aber heute nicht.")
        #expect(fit("Sie morgen kommen können.", "Ich freue mich, dass ") == "Sie morgen kommen können.")
    }

    @Test func noFullStopWhenTheSentenceGoesOn() {
        #expect(fit("Red. ", "The ", " house") == "red")
        #expect(fit("Red. ", "The ", "house") == "red ")
        #expect(fit("On Friday. ", "We meet ", ", as always") == "on Friday")
        #expect(fit("On Friday. ", "We meet ", ".") == "on Friday")
        #expect(fit("Is it red?", "", " maybe") == "Is it red?")
        #expect(fit("Well...", "", " maybe") == "Well...")
        #expect(fit("One more. ", "First. ", "Then the end.") == "One more. ")
        #expect(fit("One more.", "First. ", "\nnext line") == "One more.")
    }

    @Test func aSpaceWhereItIsMissing() {
        #expect(fit("It works.", "Hello.") == " It works.")
        #expect(fit("It works.", "I think") == " it works.")
        #expect(fit("今日は", "明日は") == "今日は")
    }
}
