import Foundation
import Testing
@testable import mindmic

@Suite("Double tap")
struct DoubleTapTests {
    private let start = Date(timeIntervalSince1970: 0)
    private func at(_ seconds: Double) -> Date { start.addingTimeInterval(seconds) }

    @Test func twoQuickTapsCount() {
        var tap = DoubleTap()
        let press1 = tap.press(at: at(0))
        #expect(!press1)
        tap.release(at: at(0.1))
        let press2 = tap.press(at: at(0.3))
        #expect(press2)
        tap.release(at: at(0.4))
        // The next press starts over.
        let press3 = tap.press(at: at(0.5))
        #expect(!press3)
    }

    @Test func slowPressesDoNotCount() {
        var tap = DoubleTap()
        _ = tap.press(at: at(0))
        tap.release(at: at(0.1))
        let press4 = tap.press(at: at(0.6))
        #expect(!press4)
        tap.release(at: at(1.2))
        let press5 = tap.press(at: at(1.3))
        #expect(!press5)
    }

    @Test func aShortcutIsNoTap() {
        var tap = DoubleTap()
        _ = tap.press(at: at(0))
        tap.reset()
        tap.release(at: at(0.1))
        let press6 = tap.press(at: at(0.2))
        #expect(!press6)
    }
}
