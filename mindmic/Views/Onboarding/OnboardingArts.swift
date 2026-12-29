import SwiftUI

/// The prints of the onboarding, drawn for a window of 940 by 780.
extension InkArt {
    static let onboardingSize = CGSize(width: 940, height: 780)

    /// Prints the art as a poster: coarse dots, and pink a little beside its place.
    func poster(in size: CGSize) -> InkArt {
        let scale = min(size.width / Self.onboardingSize.width, size.height / Self.onboardingSize.height)
        var copy = placed(
            scale: scale, x: Self.onboardingSize.width * (1 - scale), y: 0,
            dot: 11 * scale, slip: CGPoint(x: -34 * scale, y: 30 * scale)
        )
        copy.shift = CGPoint(x: -5 * scale, y: 4 * scale)
        return copy
    }

    /// The arrow of a cursor on a disc, with two lines of text.
    static let cursor = InkArt(
        pink: InkPlate([
            .fill(.dot(700, 330, 230)),
            .fill(Path(CGRect(x: 60, y: 420, width: 420, height: 60))),
            .fill(Path(CGRect(x: 60, y: 506, width: 260, height: 60))),
        ]),
        green: InkPlate([.fill(SVGPath.path("M520 190L520 560L608 478L668 610L738 578L678 450L800 446Z"))])
    )

    /// The eye with a pupil in pink on pink.
    static let openEye: InkArt = {
        var art = InkArt.eye
        art.green.marks.append(.tint(.dot(560, 420, 70), Ink.print))
        return art
    }()

    /// The key cap with any sign on it.
    static func key(sign: String) -> InkArt {
        InkArt(
            pink: InkArt.key.pink,
            green: InkPlate([
                .fill(Path(roundedRect: CGRect(x: 490, y: 230, width: 300, height: 336), cornerRadius: 46, style: .circular)),
                .cut(OnboardingKey.face(for: sign)),
            ])
        )
    }

    /// The stack of discs with ink up to a share of its height. The loose dots show how much is still to come.
    static func load(filled: CGFloat) -> InkArt {
        var art = InkArt.load
        let whole = art.pink.outline
        art.dotShape = whole
        let part = min(1, max(0, filled))
        if part < 1 {
            // The surface of the ink is an ellipse, like the discs.
            let bounds = whole.boundingRect
            let surface = CGRect(x: bounds.minX, y: bounds.maxY - bounds.height * part, width: bounds.width, height: 148)
            var ink = Path(ellipseIn: surface)
            ink.addRect(CGRect(x: bounds.minX, y: surface.midY, width: bounds.width, height: max(0, bounds.maxY - surface.midY)))
            art.pink = InkPlate([.fill(Path(whole.cgPath.union(whole.cgPath).intersection(ink.cgPath.union(ink.cgPath))))])
        }
        return art
    }

    /// Sound going into a speech bubble, with every bar as high as given.
    static func voice(_ heights: [CGFloat]) -> InkArt {
        InkArt(
            pink: InkArt.noise.pink,
            green: InkPlate(heights.enumerated().map { index, height in
                .fill(Path(CGRect(x: 40 + CGFloat(index) * 60, y: 330 - height / 2, width: 32, height: height)))
            })
        )
    }
}
