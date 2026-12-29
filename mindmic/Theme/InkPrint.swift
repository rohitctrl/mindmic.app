import SwiftUI

/// One plate of a print: shapes in a single ink, with parts left out.
struct InkPlate {
    enum Mark {
        case fill(Path)
        case line(Path, width: CGFloat, round: Bool = false)
        /// Leaves the shape unprinted.
        case cut(Path)
        case cutLine(Path, width: CGFloat, round: Bool = false)
        /// A shape in an ink of its own.
        case tint(Path, Color)
    }

    var marks: [Mark]

    init(_ marks: [Mark]) { self.marks = marks }

    /// Everything the plate covers, ignoring the parts left out.
    var outline: Path {
        var outline = Path()
        for mark in marks {
            switch mark {
            case let .fill(path), let .tint(path, _): outline.addPath(path)
            case let .line(path, width, round): outline.addPath(path.strokedPath(Self.stroke(width, round)))
            case .cut, .cutLine: break
            }
        }
        return outline
    }

    func print(in context: GraphicsContext, ink: Color, blend: GraphicsContext.BlendMode) {
        var context = context
        context.blendMode = blend
        context.drawLayer { layer in
            for mark in marks {
                switch mark {
                case let .fill(path):
                    layer.blendMode = .normal
                    layer.fill(path, with: .color(ink))
                case let .line(path, width, round):
                    layer.blendMode = .normal
                    layer.stroke(path, with: .color(ink), style: Self.stroke(width, round))
                case let .cut(path):
                    layer.blendMode = .destinationOut
                    layer.fill(path, with: .color(.black))
                case let .cutLine(path, width, round):
                    layer.blendMode = .destinationOut
                    layer.stroke(path, with: .color(.black), style: Self.stroke(width, round))
                case let .tint(path, color):
                    layer.blendMode = .normal
                    layer.fill(path, with: .color(color))
                }
            }
        }
    }

    private static func stroke(_ width: CGFloat, _ round: Bool) -> StrokeStyle {
        StrokeStyle(lineWidth: width, lineCap: round ? .round : .butt, lineJoin: round ? .round : .miter)
    }
}

/// A two colour print: a pink shape with its loose dots, and a green shape on top.
struct InkArt {
    var pink: InkPlate
    var green: InkPlate
    var scale: CGFloat = 1
    var offset: CGPoint = .zero
    var dot: CGFloat = 8
    /// How far the dots slipped away from the pink shape.
    var slip = CGPoint(x: -20, y: 16)
    var pinkInk = Ink.print
    /// How far the pink shape is printed beside its place, measured on the page.
    var shift = CGPoint.zero
    /// The shape of the loose dots, if it isn't the pink shape.
    var dotShape: Path?

    var dots: Path { dotShape ?? pink.outline }

    func placed(scale: CGFloat? = nil, x: CGFloat? = nil, y: CGFloat? = nil, dot: CGFloat? = nil, slip: CGPoint? = nil) -> InkArt {
        var copy = self
        copy.scale = scale ?? copy.scale
        copy.offset = CGPoint(x: x ?? copy.offset.x, y: y ?? copy.offset.y)
        copy.dot = dot ?? copy.dot
        copy.slip = slip ?? copy.slip
        return copy
    }
}

/// How far a print has come: 0 is bare paper, 1 is printed.
struct InkPress: Equatable {
    var pink: CGFloat = 1
    var green: CGFloat = 1

    init() {}

    /// Pink lands first, then green prints over it.
    init(progress: CGFloat) {
        pink = Self.ease(progress / 0.5)
        green = Self.ease((progress - 0.42) / 0.58)
    }

    private static func ease(_ part: CGFloat) -> CGFloat {
        let left = 1 - min(1, max(0, part))
        return 1 - left * left * left
    }
}

/// Draws a print on paper. The art was drawn for a page of `designSize`. On larger pages it keeps its distance to the anchor.
struct InkPrintView: View {
    let art: InkArt
    var designSize = CGSize(width: 740, height: 0)
    var anchor = UnitPoint.topTrailing
    var grain = true
    var press = InkPress()

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Canvas { context, size in
            let dark = colorScheme == .dark
            let blend: GraphicsContext.BlendMode = dark ? .screen : .multiply
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Ink.paper))

            var plate = context
            plate.translateBy(
                x: (size.width - designSize.width) * anchor.x + art.offset.x,
                y: (size.height - designSize.height) * anchor.y + art.offset.y
            )
            plate.scaleBy(x: art.scale, y: art.scale)

            // The slip is measured on the page, not on the scaled art. A plate that is still on its way lies further off.
            func pass(_ offset: CGPoint, _ part: CGFloat, from start: CGPoint) -> GraphicsContext {
                var pass = plate
                pass.translateBy(x: (offset.x + start.x * (1 - part)) / art.scale, y: (offset.y + start.y * (1 - part)) / art.scale)
                pass.opacity = part
                return pass
            }
            var dots = pass(art.slip, press.pink, from: CGPoint(x: -60, y: 40))
            let shape = art.dots
            dots.clip(to: shape)
            dots.opacity = 0.85 * press.pink
            dots.fill(InkDots.even(in: shape.boundingRect, spacing: art.dot / art.scale), with: .color(art.pinkInk))

            art.pink.print(in: pass(art.shift, press.pink, from: CGPoint(x: -26, y: 18)), ink: art.pinkInk, blend: blend)
            art.green.print(in: pass(.zero, press.green, from: CGPoint(x: 34, y: -22)), ink: Ink.green, blend: blend)

            if grain {
                InkGrain.cover(size, in: context, dark: dark)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Fine paper grain over a print.
enum InkGrain {
    static func cover(_ size: CGSize, in context: GraphicsContext, dark: Bool) {
        guard let image else { return }
        var context = context
        context.blendMode = dark ? .multiply : .screen
        context.opacity = dark ? 0.4 : 0.5
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .tiledImage(image))
    }

    /// A tile of even noise. The seed is fixed, so the paper looks the same every time.
    private static let image: Image? = {
        let side = 220
        var state: UInt32 = 7
        func next() -> UInt8 {
            state = state &+ 0x6D2B_79F5
            var mix = (state ^ (state >> 15)) &* (1 | state)
            mix = (mix &+ ((mix ^ (mix >> 7)) &* (61 | mix))) ^ mix
            return UInt8(truncatingIfNeeded: (mix ^ (mix >> 14)) >> 24)
        }
        let alpha: UInt32 = 70
        var pixels = [UInt8]()
        pixels.reserveCapacity(side * side * 4)
        for _ in 0..<(side * side) {
            let grey = UInt8(UInt32(next()) * alpha / 255)
            pixels += [grey, grey, grey, UInt8(alpha)]
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData),
              let tile = CGImage(
                width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
              ) else { return nil }
        return Image(decorative: tile, scale: 1)
    }()
}

/// Halftone dots on a grid turned by 28 degrees.
enum InkDots {
    private static let turn = 28 * CGFloat.pi / 180

    /// Dots of one size.
    static func even(in rect: CGRect, spacing: CGFloat) -> Path {
        grid(in: rect, spacing: spacing, anchor: .zero) { _ in spacing * 0.29 }
    }

    /// Dots that grow with `tone`, which runs from 0 (no dot) to 1 (dots touch).
    static func toned(in size: CGSize, spacing: CGFloat, tone: (CGPoint) -> CGFloat) -> Path {
        grid(in: CGRect(origin: .zero, size: size), spacing: spacing, anchor: CGPoint(x: size.width / 2, y: size.height / 2)) { point in
            spacing * 0.62 * max(0, min(1, tone(point))).squareRoot()
        }
    }

    private static func grid(in rect: CGRect, spacing: CGFloat, anchor: CGPoint, radius: (CGPoint) -> CGFloat) -> Path {
        var path = Path()
        guard spacing > 0, rect.width > 0, rect.height > 0 else { return path }
        let cosine = cos(turn), sine = sin(turn)
        // The corners of the rectangle, seen from the turned grid, say which rows and columns are needed.
        let corners = [(rect.minX, rect.minY), (rect.maxX, rect.minY), (rect.minX, rect.maxY), (rect.maxX, rect.maxY)].map { x, y in
            let dx = x - anchor.x, dy = y - anchor.y
            return CGPoint(x: (dx * cosine + dy * sine) / spacing, y: (dy * cosine - dx * sine) / spacing)
        }
        let columns = Int(corners.map(\.x).min()!.rounded(.down)) - 1...Int(corners.map(\.x).max()!.rounded(.up)) + 1
        let rows = Int(corners.map(\.y).min()!.rounded(.down)) - 1...Int(corners.map(\.y).max()!.rounded(.up)) + 1
        for column in columns {
            for row in rows {
                let i = CGFloat(column) * spacing, j = CGFloat(row) * spacing
                let point = CGPoint(x: anchor.x + i * cosine - j * sine, y: anchor.y + i * sine + j * cosine)
                guard point.x > rect.minX - spacing, point.x < rect.maxX + spacing, point.y > rect.minY - spacing, point.y < rect.maxY + spacing else { continue }
                let r = radius(point)
                guard r >= 0.5 || (r > 0 && spacing < 4) else { continue }
                path.addEllipse(in: CGRect(x: point.x - r, y: point.y - r, width: 2 * r, height: 2 * r))
            }
        }
        return path
    }
}

/// A field of halftone dots whose size follows a tone.
struct InkTone: View {
    var spacing: CGFloat = 10
    var color = Ink.print
    let tone: (CGPoint, CGSize) -> CGFloat

    var body: some View {
        Canvas { context, size in
            context.fill(InkDots.toned(in: size, spacing: spacing) { tone($0, size) }, with: .color(color))
        }
        .accessibilityHidden(true)
    }

    /// Dots that swell towards a point given from the right and bottom edge.
    static func glow(fromRight: CGFloat, fromBottom: CGFloat, reach: CGFloat, strength: CGFloat = 0.95, spacing: CGFloat = 13) -> InkTone {
        InkTone(spacing: spacing) { point, size in
            let distance = hypot(point.x - (size.width - fromRight), point.y - (size.height - fromBottom))
            return max(0, 1 - distance / reach) * strength
        }
    }
}
