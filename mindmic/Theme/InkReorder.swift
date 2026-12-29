import SwiftUI

/// Where rows go while one of them is dragged to another place.
enum InkReorder {
    /// The place the dragged row would take if it were dropped now.
    static func target(from: Int, distance: CGFloat, rowHeight: CGFloat, count: Int) -> Int {
        min(max(from + Int((distance / rowHeight).rounded()), 0), count - 1)
    }

    /// How many places another row moves to make room: one up, one down or none.
    static func shift(of index: Int, from: Int, to: Int) -> Int {
        if index > from, index <= to { return -1 }
        if index < from, index >= to { return 1 }
        return 0
    }

    /// The same move the way `move(fromOffsets:toOffset:)` counts it, which is before the row is taken out.
    static func offset(from: Int, to: Int) -> Int { to > from ? to + 1 : to }
}

/// Rows of the same height that can be dragged into another order. The row on the move turns pink.
struct InkReorderList<Item: Identifiable, Row: View>: View {
    let items: [Item]
    var rowHeight: CGFloat = 72
    let move: (IndexSet, Int) -> Void
    @ViewBuilder let row: (Item) -> Row
    @State private var drag: (from: Int, distance: CGFloat)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let target = drag.map { InkReorder.target(from: $0.from, distance: $0.distance, rowHeight: rowHeight, count: items.count) }
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                let isMoving = drag?.from == index
                HStack(spacing: 16) {
                    InkSymbol(.grip, size: 22)
                    row(item)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: rowHeight)
                .foregroundStyle(isMoving ? Ink.onPink : Ink.ink)
                .inkOnPink(isMoving)
                .background {
                    if isMoving {
                        Rectangle().fill(Ink.pink).strokeBorder(Ink.ink, lineWidth: 2).padding(.horizontal, -16)
                    }
                }
                .overlay {
                    MouseDrag { distance in
                        drag = (index, min(max(distance, -CGFloat(index) * rowHeight), CGFloat(items.count - 1 - index) * rowHeight))
                    } ended: {
                        drop()
                    }
                }
                .offset(y: isMoving ? drag?.distance ?? 0 : shift(of: index, to: target))
                .animation(isMoving || reduceMotion ? nil : .snappy(duration: 0.18), value: target)
                .zIndex(isMoving ? 1 : 0)
                .accessibilityElement(children: .combine)
                .accessibilityActions {
                    if index > 0 { Button("Move Up") { move(IndexSet(integer: index), index - 1) } }
                    if index < items.count - 1 { Button("Move Down") { move(IndexSet(integer: index), index + 2) } }
                }
            }
        }
        // The lines stay where they are while the rows move over them.
        .background(alignment: .top) {
            ZStack(alignment: .top) {
                ForEach(1..<max(items.count, 1), id: \.self) { InkRule.row.offset(y: CGFloat($0) * rowHeight) }
            }
        }
    }

    private func shift(of index: Int, to target: Int?) -> CGFloat {
        guard let drag, let target else { return 0 }
        return CGFloat(InkReorder.shift(of: index, from: drag.from, to: target)) * rowHeight
    }

    private func drop() {
        guard let drag else { return }
        let target = InkReorder.target(from: drag.from, distance: drag.distance, rowHeight: rowHeight, count: items.count)
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.18)) {
            if target != drag.from { move(IndexSet(integer: drag.from), InkReorder.offset(from: drag.from, to: target)) }
            self.drag = nil
        }
    }
}

/// Follows the mouse from press to release, measured on the page, so scrolling meanwhile counts too. The page scrolls at its edges.
private struct MouseDrag: NSViewRepresentable {
    let moved: (CGFloat) -> Void
    let ended: () -> Void

    func makeNSView(context: Context) -> Pad { Pad() }

    func updateNSView(_ pad: Pad, context: Context) {
        pad.moved = moved
        pad.ended = ended
    }

    final class Pad: NSView {
        var moved: (CGFloat) -> Void = { _ in }
        var ended: () -> Void = {}
        private var start: CGFloat = 0

        override var mouseDownCanMoveWindow: Bool { false }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
        override func mouseDown(with event: NSEvent) { start = height(of: event) }

        override func mouseDragged(with event: NSEvent) {
            autoscroll(with: event)
            moved(height(of: event) - start)
        }

        override func mouseUp(with event: NSEvent) { ended() }

        /// How far down the page the pointer is.
        private func height(of event: NSEvent) -> CGFloat {
            guard let page = enclosingScrollView?.documentView else { return -event.locationInWindow.y }
            let y = page.convert(event.locationInWindow, from: nil).y
            return page.isFlipped ? y : -y
        }
    }
}
