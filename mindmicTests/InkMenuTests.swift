import Foundation
import Testing
@testable import mindmic

@Suite("Menus")
struct InkMenuTests {
    private func list(_ titles: [(String, String?)], on: String? = nil) -> InkMenuList {
        InkMenuList(sections: [InkMenuSection(nil, titles.map { title, mark in
            InkMenuItem(title, mark: mark, isOn: title == on) {}
        })])
    }

    private var models: InkMenuList {
        list([("a/one", nil), ("b/two:free", "Free"), ("c/two", nil), ("openrouter/free", "Free")], on: "c/two")
    }

    @Test("The free filter shows only free models, together with the search")
    func filterAndSearch() {
        var list = models
        #expect(list.count(nil) == 4)
        #expect(list.count(.free) == 2)
        list.filter = .free
        #expect(list.rows.map(\.item.title) == ["b/two:free", "openrouter/free"])
        list.search = "TWO"
        #expect(list.rows.map(\.item.title) == ["b/two:free"])
        list.filter = nil
        #expect(list.rows.map(\.item.title) == ["b/two:free", "c/two"])
        list.search = "two c"
        #expect(list.rows.map(\.item.title) == ["c/two"])
        list.search = "nothing"
        #expect(list.rows.isEmpty)
        #expect(list.highlighted == nil)
    }

    @Test("The chosen row is highlighted first, and the arrows stop at the ends")
    func highlight() {
        var list = models
        #expect(list.highlighted == 2)
        list.move(5)
        #expect(list.highlighted == 3)
        list.move(-9)
        #expect(list.highlighted == 0)
        list.search = "free"
        #expect(list.highlighted == 1)
        list.move(1)
        #expect(list.highlighted == 3)
        list.jump(to: "B/")
        #expect(list.highlighted == 1)
    }

    @Test("A menu opens below, or above when there is more room, and stays on the screen")
    func place() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 700), window = CGRect(x: 100, y: 50, width: 800, height: 600)
        let size = CGSize(width: 300, height: 200)
        func frame(_ anchor: CGRect) -> CGRect { InkMenuLayout.frame(for: size, at: anchor, window: window, screen: screen) }
        #expect(frame(CGRect(x: 200, y: 500, width: 120, height: 40)) == CGRect(x: 200, y: 302, width: 300, height: 200))
        #expect(frame(CGRect(x: 200, y: 60, width: 120, height: 40)).minY == 98)
        // Lines up with the right edge of a control near the right edge of the window.
        #expect(frame(CGRect(x: 800, y: 500, width: 40, height: 40)).maxX == 840)
        let tall = InkMenuLayout.frame(for: CGSize(width: 300, height: 900), at: CGRect(x: 200, y: 300, width: 120, height: 40), window: window, screen: screen)
        #expect(screen.contains(tall))
    }

    @Test("Free models are found by price, not only by name")
    func freeModels() {
        let free = AIService.freeModels(in: [
            ["id": "a:free", "pricing": ["prompt": "0", "completion": "0"]],
            ["id": "openrouter/free", "pricing": ["prompt": "0", "completion": "0", "request": "0"]],
            ["id": "paid", "pricing": ["prompt": "0.0000008", "completion": "0"]],
            ["id": "per-request", "pricing": ["prompt": "0", "completion": "0", "request": "0.01"]],
            ["id": "openrouter/auto", "pricing": ["prompt": "-1", "completion": "-1"]],
            ["id": "unknown"],
        ])
        #expect(free == ["a:free", "openrouter/free"])
    }
}
