import SwiftUI

/// The prints in the page headers, one per page.
extension InkArt {
    /// An open mouth. Dashboard setup.
    static let mouth = InkArt(
        pink: InkPlate([.fill(.dot(640, 390, 300))]),
        green: InkPlate([
            .fill(SVGPath.path("M330 420C420 250 560 270 640 330C720 270 860 250 950 420C860 610 740 640 640 640S420 610 330 420Z")),
            .cut(SVGPath.path("M420 424C520 380 760 380 860 424C780 520 720 545 640 545S500 520 420 424Z")),
        ])
    )

    /// An ear and the sound that reaches it. Audio Input.
    static let ear = InkArt(
        pink: InkPlate([.fill(SVGPath.path("M470 360C470 160 830 130 850 370C860 480 760 500 740 570C720 660 600 670 560 590Z"))]),
        green: InkPlate((0..<6).map { index in
            let x = 430 - CGFloat(index) * 46, spread = CGFloat(index) * 20
            var wave = Path()
            wave.move(to: CGPoint(x: x, y: 250 - spread))
            wave.addQuadCurve(to: CGPoint(x: x, y: 550 + spread), control: CGPoint(x: 330 - CGFloat(index) * 62, y: 400))
            return .line(wave, width: 22)
        } + [.line(SVGPath.path("M560 380C560 250 750 230 760 370C762 440 690 440 680 500"), width: 40, round: true)]),
        scale: 0.5, offset: CGPoint(x: 354, y: -68)
    )

    /// An open eye. Permissions.
    static let eye = InkArt(
        pink: InkPlate([.fill(SVGPath.path("M200 420C360 190 760 190 920 420C760 650 360 650 200 420Z"))]),
        green: InkPlate([.fill(.dot(560, 420, 150)), .cut(.dot(560, 420, 70))] + (0..<9).map { index in
            let angle = CGFloat.pi * (1.12 + CGFloat(index) * 0.095)
            var lash = Path()
            lash.move(to: CGPoint(x: 560 + cos(angle) * 330, y: 420 + sin(angle) * 215))
            lash.addLine(to: CGPoint(x: 560 + cos(angle) * 410, y: 420 + sin(angle) * 290))
            return .line(lash, width: 16)
        }),
        scale: 0.46, offset: CGPoint(x: 362, y: -70)
    )

    /// An arrow landing on a stack of discs. AI Models.
    static let load = InkArt(
        pink: InkPlate((0..<4).map { .fill(Path(ellipseIn: CGRect(x: 400, y: 466 - CGFloat($0) * 74, width: 480, height: 148))) }),
        green: InkPlate([.fill(SVGPath.path("M560 60h160v210h110L640 470L450 270h110Z"))]),
        scale: 0.46, offset: CGPoint(x: 300, y: -66)
    )

    /// A key cap on a burst. Settings.
    static let key = InkArt(
        pink: InkPlate([.fill(.burst(center: CGPoint(x: 640, y: 360), points: 18, inner: 210, outer: 330))]),
        green: InkPlate([
            .fill(Path(roundedRect: CGRect(x: 490, y: 230, width: 300, height: 336), cornerRadius: 46, style: .circular)),
            .cutLine(SVGPath.path("M566 316h52l66 104h34M684 316h34"), width: 20, round: true),
        ]),
        scale: 0.46, offset: CGPoint(x: 310, y: -72)
    )

    /// Sound going into a speech bubble. Transcribe Audio.
    static let noise = InkArt(
        pink: InkPlate([.fill(SVGPath.path("M430 90h460v330H700L590 530V420H430Z"))]),
        green: InkPlate((3..<15).map { index in
            let height = 40 + abs(sin(CGFloat(index) * 1.3) * cos(CGFloat(index) * 0.45)) * 330
            return .fill(Path(CGRect(x: 40 + CGFloat(index) * 60, y: 330 - height / 2, width: 32, height: height)))
        }),
        scale: 0.46, offset: CGPoint(x: 296, y: -34)
    )

    /// Two sheets of paper. History.
    static let sheets = InkArt(
        pink: InkPlate([.fill(SVGPath.path("M479.4 33.4L625.6 -.3L670.6 194.6L524.4 228.3Z"))]),
        green: InkPlate([
            .fill(Path(CGRect(x: 592, y: 22, width: 160, height: 210)).turned(8, around: CGPoint(x: 672, y: 124))),
            .cutLine(SVGPath.path("M614 58h112M614 88h112M614 118h112M614 148h70").turned(8, around: CGPoint(x: 672, y: 124)), width: 11),
        ])
    )

    /// A pencil over lines of text. Enhancement.
    static let pen = InkArt(
        pink: InkPlate([.fill(SVGPath.path("M478 20h300l-14 34H464zM440 74h252l-14 34H426zM470 128h330l-14 34H456z"))]),
        green: InkPlate([
            .fill(SVGPath.path("M508 86h230v48H508L452 110z").turned(-38, around: CGPoint(x: 610, y: 110))),
            .cut(SVGPath.path("M508 86h10v48h-10zM700 86h10v48h-10z").turned(-38, around: CGPoint(x: 610, y: 110))),
        ]),
        offset: CGPoint(x: 70, y: 0)
    )

    /// A bolt on a disc. Power Mode.
    static let bolt = InkArt(
        pink: InkPlate([.fill(.dot(628, 98, 118))]),
        green: InkPlate([.fill(SVGPath.path("M676 -26L540 112H622L590 214L730 72H648Z"))])
    )

    /// A capital and a small letter. Dictionary.
    static let letters = InkArt(
        pink: InkPlate([.fill(SVGPath.path(
            "M1.3 -0.0L74.2 -217.8L143.6 -217.8L216.2 -0.0L158.4 -0.0L109.6 -174.6L107.6 -174.6L58.4 -0.0ZM42.6 -38.6L42.6 -76.2L181.5 -76.2L181.5 -38.6Z"
        ).offsetBy(dx: 430, dy: 196))]),
        green: InkPlate([.fill(SVGPath.path(
            "M57.8 4.6Q44.6 4.6 32.7 -0.0Q20.8 -4.6 13.2 -15.0Q5.6 -25.4 5.6 -42.9Q5.6 -59.1 11.9 -69.1Q18.2 -79.2 28.7 -85.3Q39.3 -91.4 51.8 -94.5" +
            "Q64.4 -97.7 76.6 -100.0Q93.7 -103.3 102.3 -105.3Q110.9 -107.2 114.0 -109.9Q117.2 -112.5 117.2 -117.2Q117.2 -126.7 110.1 -131.7" +
            "Q103.0 -136.6 91.4 -136.6Q84.2 -136.6 76.9 -134.0Q69.6 -131.3 65.0 -124.6Q60.4 -117.8 60.7 -105.3L13.2 -108.6Q12.5 -129.4 19.5 -143.1" +
            "Q26.4 -156.8 38.4 -164.5Q50.5 -172.3 64.8 -175.6Q79.2 -178.9 93.4 -178.9Q119.5 -178.9 136.3 -169.1Q153.1 -159.4 161.2 -141.1Q169.3 -122.8 169.3 -96.7" +
            "L169.3 -65.7Q169.3 -54.8 169.3 -43.7Q169.3 -32.7 169.3 -21.8Q169.3 -10.9 169.3 -0.0L123.1 -0.0Q123.1 -11.9 123.1 -24.1Q123.1 -36.3 123.1 -49.8" +
            "L121.1 -49.8Q119.8 -35.0 111.4 -22.6Q103.0 -10.2 89.3 -2.8Q75.6 4.6 57.8 4.6ZM79.9 -34.3Q85.5 -34.3 91.9 -36.5Q98.3 -38.6 104.1 -43.6" +
            "Q109.9 -48.5 113.5 -57.3Q117.2 -66.0 117.2 -78.9L117.2 -86.8L126.1 -87.8Q123.4 -83.5 117.3 -80.9Q111.2 -78.2 103.6 -76.7Q96.0 -75.2 88.3 -73.8" +
            "Q80.5 -72.3 73.9 -69.8Q67.3 -67.3 63.2 -63.2Q59.1 -59.1 59.1 -51.8Q59.1 -43.2 65.2 -38.8Q71.3 -34.3 79.9 -34.3Z"
        ).offsetBy(dx: 570, dy: 196))])
    )

    /// A ribbon with a tick. Mindmic Pro.
    static let rosette = InkArt(
        pink: InkPlate([.fill(.scallop(center: CGPoint(x: 626, y: 80), bumps: 16, radius: 96, bulge: 1.05))]),
        green: InkPlate([
            .fill(SVGPath.path("M566 100L520 240L566 226L592 262L640 120Z")),
            .fill(SVGPath.path("M686 100L732 240L686 226L660 262L612 120Z")),
            .fill(.dot(626, 80, 62)),
            .cutLine(SVGPath.path("M596 82l22 22 38-44"), width: 15),
        ])
    )
}

extension Path {
    static func dot(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius))
    }

    static func burst(center: CGPoint, points: Int, inner: CGFloat, outer: CGFloat) -> Path {
        var path = Path()
        path.addLines((0..<points * 2).map { index in
            let angle = CGFloat(index) / CGFloat(points) * .pi
            let radius = index.isMultiple(of: 2) ? inner : outer
            return CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
        })
        path.closeSubpath()
        return path
    }

    static func scallop(center: CGPoint, bumps: Int, radius: CGFloat, bulge: CGFloat) -> Path {
        func point(_ index: Int) -> CGPoint {
            let angle = CGFloat(index) / CGFloat(bumps) * 2 * .pi
            return CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
        }
        let r = radius * sin(.pi / CGFloat(bumps)) * bulge
        let steps = (1...bumps).map { "A\(r) \(r) 0 0 1 \(point($0).x) \(point($0).y)" }.joined()
        return SVGPath.path("M\(point(0).x) \(point(0).y)\(steps)Z")
    }

    func turned(_ degrees: CGFloat, around center: CGPoint) -> Path {
        applying(
            CGAffineTransform(translationX: center.x, y: center.y)
                .rotated(by: degrees * .pi / 180)
                .translatedBy(x: -center.x, y: -center.y)
        )
    }
}
