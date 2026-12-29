import SwiftUI

/// The app's icons: square ended strokes on a 20 by 20 grid.
enum InkIcon: CaseIterable {
    case gauge, wave, page, layers, pencil, bolt, shield, mic, book, sliders
    case seal, upDown, down, up, right, tick, cross, plus, minus, search
    case copy, save, trash, folder, play, pause, redo, info, external, grip
    case keys, globe, drive, cloud, more, chat, mail, code, help, mac
    case list, screen, cursor, gift, headphones, loop, star, clipboard, bars, sort
    case eye, warning, sound
    // For prompts
    case textbox, message, people, speaker, briefcase, terminal, article, bookmark, video, music, photo, brush

    enum Part {
        /// A stroke. A width of its own replaces the icon's line width.
        case line(String, width: CGFloat? = nil)
        /// A filled shape without a stroke.
        case fill(String)
        /// A filled shape with a stroke.
        case solid(String)
    }

    var parts: [Part] {
        switch self {
        case .gauge: [.line("M3.2 15.5a8 8 0 1 1 13.6 0"), .line("M10 11.5l3.5-4.5")]
        case .wave: [.line("M2 8v4M6 4v12M10 7v6M14 2.5v15M18 8v4")]
        case .page: [.line("M4 2h8l4 4v12H4z"), .line("M7 9.5h6M7 13.5h6")]
        case .layers: [.line("M10 2.2l8 4-8 4-8-4z"), .line("M2 10.2l8 4 8-4M2 14.2l8 4 8-4")]
        case .pencil: [.line("M3 17l1-4.5L13.5 3 17 6.5 7.5 16z"), .line("M11.3 5.2l3.5 3.5")]
        case .bolt: [.line("M11.5 2L4 11.5h5L8.5 18 16 8.5h-5z")]
        case .shield: [.line("M10 2l7 2.5V10c0 4-3 6.8-7 8-4-1.2-7-4-7-8V4.5z")]
        case .mic: [.line("M7 2h6v9H7z"), .line("M3.5 9v1.5a6.5 4.5 0 0 0 13 0V9M10 15v3.5")]
        case .book: [.line("M4 2h12v16H4z"), .line("M7.2 12.5L10 5.5l2.8 7M8.2 10.2h3.6")]
        case .sliders: [.line("M2 6h7M13 6h5M2 14h3M9 14h9"), .line("M9 4h4v4H9zM5 12h4v4H5z")]
        case .seal: [.line("M10 1.8l2.3 1.9 3-0.10.8 2.9 2.4 1.7-1 2.8 1 2.8-2.4 1.7-0.8 2.9-3-0.1L10 18.2 7.7 16.3l-3 0.1-0.8-2.9-2.4-1.7 1-2.8-1-2.8 2.4-1.70.8-2.9 3 0.1z"), .line("M6.8 10.2l2.2 2.2 4.2-4.6")]
        case .upDown: [.line("M6 8l4-4 4 4M6 12l4 4 4-4")]
        case .down: [.line("M4 7.5l6 6 6-6")]
        case .up: [.line("M4 12.5l6-6 6 6")]
        case .right: [.line("M7.5 4l6 6-6 6")]
        case .tick: [.line("M3.5 10.5l4.3 4.3L16.5 5")]
        case .cross: [.line("M4.5 4.5l11 11M15.5 4.5l-11 11")]
        case .plus: [.line("M10 3v14M3 10h14")]
        case .minus: [.line("M3 10h14")]
        case .search: [.line("M3 8.5a5.5 5.5 0 1 0 11 0a5.5 5.5 0 1 0 -11 0z"), .line("M12.7 12.7L18 18")]
        case .copy: [.line("M7 7h10v10H7z"), .line("M13 7V3H3v10h4")]
        case .save: [.line("M10 2.5v10M5.5 8.5L10 13l4.5-4.5M3 13v4.5h14V13")]
        case .trash: [.line("M3 5.5h14M7.5 5.5V3h5v2.5M5 5.5L5.8 17.5h8.4L15 5.5")]
        case .folder: [.line("M2 4h6l2 2.5h8V17H2z")]
        case .play: [.solid("M5.5 3.5v13L16 10z")]
        case .pause: [.line("M6 3.5v13M14 3.5v13", width: 4)]
        case .redo: [.line("M16.5 10A6.5 6.5 0 1 1 14 4.9"), .line("M14.8 1.5v4h-4")]
        case .info: [.line("M2.5 10a7.5 7.5 0 1 0 15 0a7.5 7.5 0 1 0 -15 0z"), .line("M10 9v5M10 5.7v1.8")]
        case .external: [.line("M8 4H3v13h13v-5M11.5 2.5H17.5V8.5M17 3l-7.5 7.5")]
        case .grip: [.line("M3 6h14M3 10h14M3 14h14")]
        case .keys: [.line("M1.5 5h17v10h-17z"), .line("M4.5 8.2h2M9 8.2h2M13.5 8.2h2M6 11.8h8")]
        case .globe: [.line("M2.5 10a7.5 7.5 0 1 0 15 0a7.5 7.5 0 1 0 -15 0z"), .line("M2.5 10h15M10 2.5c-5 4.5-5 10.5 0 15 5-4.5 5-10.5 0-15")]
        case .drive: [.line("M2 10.5L4.5 4h11L18 10.5V16H2z"), .line("M2 10.5h16M13.5 13.3h1.5")]
        case .cloud: [.line("M5.5 16a3.8 3.8 0 0 1-0.3-7.6A5 5 0 0 1 14.8 8 4 4 0 0 1 14.5 16z")]
        case .more: [.fill("M3 8.5h3v3H3zM8.5 8.5h3v3h-3zM14 8.5h3v3h-3z")]
        case .chat: [.line("M2.5 3.5h15v10H9L5 17v-3.5H2.5z")]
        case .mail: [.line("M2 4h16v12H2z"), .line("M2 5l8 6.5L18 5")]
        case .code: [.line("M7 5l-5 5 5 5M13 5l5 5-5 5")]
        case .help: [.line("M2.5 3h15v10.5H9L5 17v-3.5H2.5z"), .line("M10 5.5v3.5M10 10.3v1.2")]
        case .mac: [.line("M3.5 4h13v9h-13z"), .line("M1.5 16h17")]
        case .list: [.line("M8 5h10M8 10h10M8 15h10"), .line("M2 4h2.5v2.5H2zM2 8.8h2.5v2.5H2zM2 13.5h2.5V16H2z", width: 1.5)]
        case .screen: [.line("M2 3.5h16v10.5H2z"), .line("M6.5 17.5h7")]
        case .cursor: [.line("M5 2.5v13l3.5-3 2.3 5 2.7-1.2-2.3-4.8H16z")]
        case .gift: [.line("M2.5 6.5h15v4h-15zM4 10.5h12V18H4z"), .line("M10 6.5V18M10 6.5C6 6.5 5 2 7.5 2S10 6.5 10 6.5s0-4.5 2.5-4.5S14 6.5 10 6.5")]
        case .headphones: [.line("M3 13v-3a7 7 0 0 1 14 0v3"), .line("M2.5 11.5H6v5H2.5zM14 11.5h3.5v5H14z")]
        case .loop: [.line("M6 6.5c-5 0-5 7 0 7 4 0 4-7 8-7 5 0 5 7 0 7-4 0-4-7-8-7z")]
        case .star: [.line("M10 2l2.4 5.3 5.60.6-4.2 3.8 1.2 5.7L10 14.5 5 17.4l1.2-5.7L2 7.9l5.6-0.6z")]
        case .clipboard: [.line("M5 4h10v14H5z"), .line("M7.5 2h5v4h-5z")]
        case .bars: [.line("M3 17V9M8 17V3M13 17v-6M18 17V6")]
        case .sort: [.line("M6 3v14M2.5 13.5L6 17l3.5-3.5M14 17V3M10.5 6.5L14 3l3.5 3.5")]
        case .eye: [.line("M1.5 10C5 4 15 4 18.5 10 15 16 5 16 1.5 10z"), .line("M7.5 10a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0 -5 0z")]
        case .warning: [.line("M10 2.5L18.5 17h-17z"), .line("M10 7.5v4.5M10 13.3v1.6")]
        case .sound: [.line("M3 7.5h3.5L11 3.5v13L6.5 12.5H3z"), .line("M14 7a4.5 4.5 0 0 1 0 6")]
        case .textbox: [.line("M2 4h16v12H2z"), .line("M6.5 7.2v5.6M4.7 7.2h3.6M4.7 12.8h3.6")]
        case .message: [.line("M10 3c4.6 0 8 2.5 8 6s-3.4 6-8 6c-0.9 0-1.8-0.1-2.6-0.3L3 17l0.9-3.6C2.7 12.300 2 10.7 2 9c0-3.5 3.400-6 8-6z")]
        case .people: [.line("M4.500 6a2.700 2.700 0 1 0 5.400 0a2.700 2.700 0 1 0 -5.400 0z"), .line("M2 17v-1.500a4 4 0 0 1 4-4h2.400a4 4 0 0 1 4 4V17"), .line("M12.300 3.400a2.700 2.700 0 0 1 0 5.200M14.500 11.700a4 4 0 0 1 3.500 3.900V17")]
        case .speaker: [.line("M7.300 6.500a2.700 2.700 0 1 0 5.400 0a2.700 2.700 0 1 0 -5.400 0z"), .line("M4.500 17.500v-1.500a4 4 0 0 1 4-4h3a4 4 0 0 1 4 4v1.500"), .line("M4 2.800a6 6 0 0 0 0 7.400M16 2.800a6 6 0 0 1 0 7.400")]
        case .briefcase: [.line("M2 6.500h16V17H2z"), .line("M7 6.500V3h6v3.500M2 11.500h16")]
        case .terminal: [.line("M2 3.500h16v13H2z"), .line("M5 7.200l3 2.800-3 2.800M10 12.800h4.500")]
        case .article: [.line("M3.500 2h13v16h-13z"), .line("M6.700 5.300h6.600v4H6.700zM6 13.700h8")]
        case .bookmark: [.line("M5 2.500h10v15l-5-4-5 4z")]
        case .video: [.line("M2 5h10.500v10H2z"), .line("M12.500 9L18 5.800v8.400L12.500 11")]
        case .music: [.line("M7.500 15V4.500L17 2.800V13"), .line("M2.500 15a2.500 2.300 0 1 0 5 0a2.500 2.300 0 1 0 -5 0zM12 13a2.500 2.300 0 1 0 5 0a2.500 2.300 0 1 0 -5 0z")]
        case .photo: [.line("M2 3.500h16v13H2z"), .line("M2.700 14.800l4.300-4.300 3.500 3.500 2.300-2.300 4.500 4.300"), .fill("M12.300 6h2.500v2.500h-2.500z")]
        case .brush: [.line("M17.700 2.300l-8 8"), .line("M8.300 9.600l2.700 2.700c0.400 3-2.400 5.200-8 5.200 1.600-1 1.700-2.200 1.900-3.800 0.200-2 1.500-3.700 3.400-4.100z")]
        }
    }

    /// Everything the icon covers, on its 20 by 20 grid.
    func outline(lineWidth: CGFloat) -> Path {
        var outline = Path()
        for part in parts {
            switch part {
            case let .line(data, width):
                outline.addPath(SVGPath.path(data).strokedPath(Self.stroke(width ?? lineWidth)))
            case let .fill(data):
                outline.addPath(SVGPath.path(data))
            case let .solid(data):
                let path = SVGPath.path(data)
                outline.addPath(path)
                outline.addPath(path.strokedPath(Self.stroke(lineWidth)))
            }
        }
        return outline
    }

    /// The icon as a picture, for system menus. The system gives it the colour of the menu's text.
    func image(size: CGFloat = 16) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size), flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.scaleBy(x: size / 20, y: size / 20)
            context.addPath(outline(lineWidth: 2).cgPath)
            context.fillPath()
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func stroke(_ width: CGFloat) -> StrokeStyle {
        StrokeStyle(lineWidth: width, lineCap: .butt, lineJoin: .miter)
    }
}

/// Draws an icon in the current foreground colour. It is decoration: the control around it carries the name.
struct InkSymbol: View {
    let icon: InkIcon
    var size: CGFloat = 20
    var weight: CGFloat = 2

    init(_ icon: InkIcon, size: CGFloat = 20, weight: CGFloat = 2) {
        self.icon = icon
        self.size = size
        self.weight = weight
    }

    var body: some View {
        Outline(icon: icon, weight: weight)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    private struct Outline: Shape {
        let icon: InkIcon
        let weight: CGFloat

        func path(in rect: CGRect) -> Path {
            let scale = min(rect.width, rect.height) / 20
            return icon.outline(lineWidth: weight)
                .applying(CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: scale, y: scale))
        }
    }
}
