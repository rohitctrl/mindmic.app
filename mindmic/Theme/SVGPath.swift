import SwiftUI

/// Turns SVG path data into a `Path`, so icons and prints can use the exact data they were drawn with.
/// Covers every path command: M L H V C S Q T A Z, absolute and relative.
enum SVGPath {
    static func path(_ data: String) -> Path {
        var reader = Reader(data)
        var path = Path()
        var command: Character = "M"
        var point = CGPoint.zero
        var start = CGPoint.zero
        var cubicHandle: CGPoint?
        var quadHandle: CGPoint?

        while reader.hasMore {
            if let next = reader.nextCommand() {
                command = next
            }
            let relative = command.isLowercase
            let origin = relative ? point : .zero

            func target() -> CGPoint? {
                guard let x = reader.number(), let y = reader.number() else { return nil }
                return CGPoint(x: origin.x + x, y: origin.y + y)
            }

            var newCubicHandle: CGPoint?
            var newQuadHandle: CGPoint?

            switch command.uppercased() {
            case "M":
                guard let to = target() else { return path }
                path.move(to: to)
                point = to
                start = to
                command = relative ? "l" : "L"
            case "L":
                guard let to = target() else { return path }
                path.addLine(to: to)
                point = to
            case "H":
                guard let x = reader.number() else { return path }
                point.x = origin.x + x
                path.addLine(to: point)
            case "V":
                guard let y = reader.number() else { return path }
                point.y = origin.y + y
                path.addLine(to: point)
            case "C":
                guard let first = target(), let second = target(), let to = target() else { return path }
                path.addCurve(to: to, control1: first, control2: second)
                newCubicHandle = second
                point = to
            case "S":
                guard let second = target(), let to = target() else { return path }
                path.addCurve(to: to, control1: cubicHandle.map { point.mirroring($0) } ?? point, control2: second)
                newCubicHandle = second
                point = to
            case "Q":
                guard let handle = target(), let to = target() else { return path }
                path.addQuadCurve(to: to, control: handle)
                newQuadHandle = handle
                point = to
            case "T":
                guard let to = target() else { return path }
                let handle = quadHandle.map { point.mirroring($0) } ?? point
                path.addQuadCurve(to: to, control: handle)
                newQuadHandle = handle
                point = to
            case "A":
                guard let rx = reader.number(), let ry = reader.number(), let rotation = reader.number(),
                      let largeArc = reader.flag(), let sweep = reader.flag(), let to = target() else { return path }
                path.addArc(from: point, to: to, radii: CGSize(width: rx, height: ry), rotation: rotation, largeArc: largeArc, sweep: sweep)
                point = to
            case "Z":
                path.closeSubpath()
                path.move(to: start)
                point = start
            default:
                return path
            }

            cubicHandle = newCubicHandle
            quadHandle = newQuadHandle
        }
        return path
    }

    private struct Reader {
        private let characters: [Character]
        private var index = 0

        init(_ data: String) { characters = Array(data) }

        var hasMore: Bool {
            mutating get {
                skipSeparators()
                return index < characters.count
            }
        }

        mutating func nextCommand() -> Character? {
            skipSeparators()
            guard index < characters.count, characters[index].isLetter else { return nil }
            defer { index += 1 }
            return characters[index]
        }

        /// Numbers may follow each other without a gap, as in "3.5-4.5" or ".5.5".
        mutating func number() -> CGFloat? {
            skipSeparators()
            let first = index
            var seenPoint = false
            while index < characters.count {
                let character = characters[index]
                if character.isNumber {
                    index += 1
                } else if character == ".", !seenPoint {
                    seenPoint = true
                    index += 1
                } else if character == "-" || character == "+", index == first {
                    index += 1
                } else {
                    break
                }
            }
            guard index > first, let value = Double(String(characters[first..<index])) else {
                index = characters.count
                return nil
            }
            return value
        }

        mutating func flag() -> Bool? {
            skipSeparators()
            guard index < characters.count, characters[index] == "0" || characters[index] == "1" else { return nil }
            defer { index += 1 }
            return characters[index] == "1"
        }

        private mutating func skipSeparators() {
            while index < characters.count, characters[index] == "," || characters[index].isWhitespace { index += 1 }
        }
    }
}

private extension CGPoint {
    func mirroring(_ other: CGPoint) -> CGPoint { CGPoint(x: 2 * x - other.x, y: 2 * y - other.y) }
}

private extension Path {
    /// Endpoint form of an elliptical arc, drawn with one curve per quarter turn.
    mutating func addArc(from: CGPoint, to: CGPoint, radii: CGSize, rotation: CGFloat, largeArc: Bool, sweep: Bool) {
        guard from != to else { return }
        var rx = abs(radii.width), ry = abs(radii.height)
        guard rx > 0, ry > 0 else {
            addLine(to: to)
            return
        }

        let angle = rotation * .pi / 180
        let cosine = cos(angle), sine = sin(angle)
        let halfX = (from.x - to.x) / 2, halfY = (from.y - to.y) / 2
        let x1 = cosine * halfX + sine * halfY
        let y1 = -sine * halfX + cosine * halfY

        let reach = (x1 * x1) / (rx * rx) + (y1 * y1) / (ry * ry)
        if reach > 1 {
            rx *= reach.squareRoot()
            ry *= reach.squareRoot()
        }

        let top = rx * rx * ry * ry - rx * rx * y1 * y1 - ry * ry * x1 * x1
        let bottom = rx * rx * y1 * y1 + ry * ry * x1 * x1
        let factor = max(0, top / bottom).squareRoot() * (largeArc == sweep ? -1 : 1)
        let cx = factor * rx * y1 / ry
        let cy = -factor * ry * x1 / rx
        let center = CGPoint(x: cosine * cx - sine * cy + (from.x + to.x) / 2, y: sine * cx + cosine * cy + (from.y + to.y) / 2)

        let first = atan2((y1 - cy) / ry, (x1 - cx) / rx)
        var turn = atan2((-y1 - cy) / ry, (-x1 - cx) / rx) - first
        if sweep, turn < 0 { turn += 2 * .pi }
        if !sweep, turn > 0 { turn -= 2 * .pi }

        func place(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: center.x + cosine * rx * x - sine * ry * y, y: center.y + sine * rx * x + cosine * ry * y)
        }

        let pieces = max(1, Int((abs(turn) / (.pi / 2) - 0.0001).rounded(.up)))
        let step = turn / CGFloat(pieces)
        let handle = 4 / 3 * tan(step / 4)
        for piece in 0..<pieces {
            let a = first + CGFloat(piece) * step, b = a + step
            addCurve(
                to: piece == pieces - 1 ? to : place(cos(b), sin(b)),
                control1: place(cos(a) - handle * sin(a), sin(a) + handle * cos(a)),
                control2: place(cos(b) + handle * sin(b), sin(b) - handle * cos(b))
            )
        }
    }
}
