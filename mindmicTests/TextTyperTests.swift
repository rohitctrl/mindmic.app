import Carbon
import Testing
@testable import mindmic

@Suite("Typing the text")
@MainActor
struct TextTyperTests {
    @Test func everyCharacterIsTyped() {
        let a = TextTyper.Key(code: 0), bigA = TextTyper.Key(code: 0, flags: .maskShift)
        let strokes = TextTyper.strokes(for: "aA👋🏽\r\n", keys: ["a": a, "A": bigA])
        #expect(strokes.map(\.text) == ["a", "A", "👋🏽", "\r"])
        #expect(strokes[0].key == a)
        #expect(strokes[1].key == bigA)
        // Return alone would send the message in many apps.
        #expect(strokes[3].key == TextTyper.Key(code: CGKeyCode(kVK_Return), flags: .maskShift))
    }

    @Test func knowsTheKeysOfTheLayout() {
        let keys = TextTyper.keysOfLayout()
        #expect(keys[" "] == TextTyper.Key(code: CGKeyCode(kVK_Space)))
        #expect(keys["1"] != nil)
        #expect(keys["?"] != nil)
    }
}
