import SwiftUI

/// The colours of Two Inks: pink and green on paper, with one dark ink for lines and text.
/// Pink means selected or happening now, green means done or allowed.
enum Ink {
    struct Shade {
        let light: UInt32
        let dark: UInt32

        var nsColor: NSColor {
            NSColor(name: nil) { appearance in
                appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(ink: dark) : NSColor(ink: light)
            }
        }

        var color: Color { Color(nsColor: nsColor) }

        /// The light mode colour in both modes, for things that always look the same.
        var fixed: Color { Color(nsColor: NSColor(ink: light)) }
    }

    enum Shades {
        static let paper = Shade(light: 0xf3f4f1, dark: 0x0b2e20)
        static let ink = Shade(light: 0x0d3d2a, dark: 0xeef3ee)
        static let soft = Shade(light: 0x2c5a47, dark: 0xa9c4b6)
        static let placeholder = Shade(light: 0x557668, dark: 0x8fae9f)
        static let line = Shade(light: 0x97aba1, dark: 0x406653)
        static let track = Shade(light: 0xcad3cd, dark: 0x28503d)
        static let pink = Shade(light: 0xff8fc2, dark: 0xff8fc3)
        static let onPink = Shade(light: 0x0d3d2a, dark: 0x0b2e20)
        static let hot = Shade(light: 0xff5fa8, dark: 0xff6fb2)
        static let green = Shade(light: 0x12a067, dark: 0x35c489)
        static let onGreen = Shade(light: 0xf3f4f1, dark: 0x0b2e20)
        static let onInk = Shade(light: 0xffd3e6, dark: 0x0b2e21)
        static let off = Shade(light: 0x7f998d, dark: 0x5f8171)
        static let print = Shade(light: 0xff7ab5, dark: 0xff7ab5)
    }

    static let paper = Shades.paper.color
    static let ink = Shades.ink.color
    static let soft = Shades.soft.color
    static let placeholder = Shades.placeholder.color
    static let line = Shades.line.color
    static let track = Shades.track.color
    static let pink = Shades.pink.color
    static let onPink = Shades.onPink.color
    static let hot = Shades.hot.color
    static let green = Shades.green.color
    static let onGreen = Shades.onGreen.color
    static let onInk = Shades.onInk.color
    static let off = Shades.off.color
    static let print = Shades.print.color

    /// Covers the window behind a sheet.
    static let veil = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            ? NSColor(ink: 0x04130c).withAlphaComponent(0.72)
            : NSColor(ink: 0x0d3d2a).withAlphaComponent(0.6)
    })
}

private extension NSColor {
    convenience init(ink hex: UInt32) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xff) / 255,
            green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255,
            alpha: 1
        )
    }
}

extension View {
    /// Colours only the view itself. SwiftUI's own version also fills the title bar as soon as the view reaches into it,
    /// so a button near the top of the window would grow up to the edge.
    func background(_ color: Color) -> some View {
        background(color, ignoresSafeAreaEdges: [])
    }
}
