import CoreText
import SwiftUI

// What the onboarding says and does. Nothing in here touches the system, so all of it can be tested.

enum OnboardingStep: Int, CaseIterable {
    case welcome, microphone, accessibility, screen, shortcut, model, tryOut

    var next: OnboardingStep? { OnboardingStep(rawValue: rawValue + 1) }

    var title: [String] {
        switch self {
        case .welcome: ["Talk loud.", "Type nothing."]
        case .microphone: ["All ears"]
        case .accessibility: ["Hands off"]
        case .screen: ["Eyes open"]
        case .shortcut: ["Push here"]
        case .model: ["Load the ink"]
        case .tryOut: ["Make some noise"]
        }
    }

    var text: String {
        switch self {
        case .welcome: "Mindmic turns speech into text in every app on your Mac."
        case .microphone: "Turn on the microphone so Mindmic can hear you."
        case .accessibility: "Accessibility access lets Mindmic do the typing, wherever your cursor is."
        case .screen: "Mindmic reads on screen text to get the details right. It stays on your Mac unless you turn on Context Awareness."
        case .shortcut: "Choose the key that starts and stops recording."
        case .model: "Download the model once. It runs offline from then on."
        case .tryOut: ""
        }
    }
}

struct OnboardingButton: Equatable {
    enum Action {
        case next, finish, askForAccess, openMicrophoneSettings, download, setDefault
    }

    let title: String
    let action: Action
    let isEnabled: Bool

    init(_ title: String, _ action: Action, isEnabled: Bool = true) {
        self.title = title
        self.action = action
        self.isEnabled = isEnabled
    }
}

/// Everything the buttons depend on.
struct OnboardingState: Equatable {
    enum Microphone { case missing, refused, allowed }

    enum Model {
        case missing, downloading, failed, onDisk, ready

        init(isDownloading: Bool, isOnDisk: Bool, isDefault: Bool, hasFailed: Bool) {
            if isOnDisk {
                self = isDefault ? .ready : .onDisk
            } else if isDownloading {
                self = .downloading
            } else {
                self = hasFailed ? .failed : .missing
            }
        }
    }

    var microphone = Microphone.missing
    var hasAccessibility = false
    var hasScreenRecording = false
    var hasShortcut = false
    var model = Model.missing
    var hasText = false

    func hasAccess(for step: OnboardingStep) -> Bool {
        switch step {
        case .microphone: microphone == .allowed
        case .accessibility: hasAccessibility
        case .screen: hasScreenRecording
        default: true
        }
    }

    func button(for step: OnboardingStep) -> OnboardingButton {
        switch step {
        case .welcome:
            return OnboardingButton("Get Started", .next)
        case .microphone, .accessibility, .screen:
            if hasAccess(for: step) { return OnboardingButton("Continue", .next) }
            // macOS shows its question only once. After a no, only System Settings can change it.
            if step == .microphone, microphone == .refused { return OnboardingButton("Open System Settings", .openMicrophoneSettings) }
            return OnboardingButton("Enable Access", .askForAccess)
        case .shortcut:
            return OnboardingButton(hasShortcut ? "Continue" : "Set Shortcut", .next, isEnabled: hasShortcut)
        case .model:
            switch model {
            case .missing: return OnboardingButton("Download Model", .download)
            case .downloading: return OnboardingButton("Downloading", .download, isEnabled: false)
            case .failed: return OnboardingButton("Retry", .download)
            case .onDisk: return OnboardingButton("Set as Default", .setDefault)
            case .ready: return OnboardingButton("Continue", .next)
            }
        case .tryOut:
            return OnboardingButton("Complete Setup", .finish, isEnabled: hasText)
        }
    }

    func skip(for step: OnboardingStep) -> OnboardingButton? {
        switch step {
        case .welcome: OnboardingButton("Skip Tour", .finish)
        case .microphone, .accessibility, .screen: hasAccess(for: step) ? nil : OnboardingButton("Skip for now", .next)
        case .shortcut: nil
        case .model: model == .ready ? nil : OnboardingButton("Skip for now", .next)
        case .tryOut: hasText ? nil : OnboardingButton("Skip for now", .finish)
        }
    }

    /// How much of a size such as "547 MB" is there already.
    static func progress(_ value: Double, of size: String) -> String {
        let value = min(1, max(0, value))
        let parts = size.split(separator: " ")
        guard parts.count == 2, let total = Double(parts[0]) else { return "\(Int((value * 100).rounded()))%" }
        let done = String(format: parts[0].contains(".") ? "%.1f" : "%.0f", total * value)
        return "\(done) of \(size)"
    }
}

/// The list next to the text area.
enum OnboardingTryOut {
    static let lines = ["Click the text area", "Press your shortcut key", "Say something", "Press your shortcut key again"]

    /// The line to do next, or none when it is done.
    static func current(isFocused: Bool, isRecording: Bool, hasSpoken: Bool, hasText: Bool) -> Int? {
        if isRecording { return hasSpoken ? 3 : 2 }
        if hasText { return nil }
        return isFocused ? 1 : 0
    }
}

/// The key on the poster and on the tiles.
enum OnboardingKey {
    /// "Right Option (⌥)" gives "⌥".
    static func sign(for name: String) -> String {
        guard let open = name.firstIndex(of: "("), let close = name.lastIndex(of: ")") else { return name.lowercased() }
        return String(name[name.index(after: open)..<close])
    }

    static func name(for name: String) -> String {
        name.prefix { $0 != "(" }.trimmingCharacters(in: .whitespaces)
    }

    /// The part of the key cap that carries the sign.
    private static let center = CGPoint(x: 640, y: 366)
    private static let room = CGSize(width: 226, height: 150)

    /// A sign as a shape in the middle of the key cap.
    static func face(for sign: String) -> Path {
        let line: (path: Path, width: CGFloat)
        switch sign {
        case "": return Path()
        case "\u{2325}": line = (SVGPath.path("M566 316h52l66 104h34M684 316h34"), 20)
        case "\u{2303}": line = (SVGPath.path("M572 400L640 332L708 400"), 22)
        case "\u{2318}":
            line = (SVGPath.path("M612 338V394A25 25 0 1 1 587 394H693A25 25 0 1 1 668 394V338A25 25 0 1 1 693 338H587A25 25 0 1 1 612 338Z"), 18)
        case "\u{21E7}": line = (SVGPath.path("M640 300L716 380H674V430H606V380H564Z"), 18)
        default: return letters(sign)
        }
        return line.path.strokedPath(StrokeStyle(lineWidth: line.width, lineCap: .round, lineJoin: .round))
    }

    /// Any other sign is set in the app's typeface, as large as the key allows.
    private static func letters(_ text: String) -> Path {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: InkFont.nsFont(150, .heavy)]))
        let outline = CGMutablePath()
        for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var places = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(), &glyphs)
            CTRunGetPositions(run, CFRange(), &places)
            // The signs of the modifier keys come from another font than the letters.
            guard let font = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] else { continue }
            for (glyph, place) in zip(glyphs, places) {
                guard let shape = CTFontCreatePathForGlyph(font as! CTFont, glyph, nil) else { continue }
                outline.addPath(shape, transform: CGAffineTransform(translationX: place.x, y: place.y))
            }
        }
        let bounds = outline.boundingBoxOfPath
        guard bounds.width > 0, bounds.height > 0 else { return Path() }
        let scale = min(1, room.width / bounds.width, room.height / bounds.height)
        // Glyphs are drawn upwards, the poster downwards.
        return Path(outline).applying(
            CGAffineTransform(translationX: center.x, y: center.y).scaledBy(x: scale, y: -scale).translatedBy(x: -bounds.midX, y: -bounds.midY)
        )
    }
}

/// The green bars of the last poster. What the microphone hears comes in at the left and travels to the speech bubble.
struct VoiceBars: Equatable {
    static let low: CGFloat = 40
    static let high: CGFloat = 370
    /// Below this, the recorder shows nothing either.
    private static let quiet = 0.3

    /// The bars as drawn, for as long as nobody records.
    static let resting: [CGFloat] = (0..<15).map { index in
        low + abs(sin(CGFloat(index) * 1.3) * cos(CGFloat(index) * 0.45)) * (high - low)
    }

    private(set) var heights = [CGFloat](repeating: low, count: 15)

    /// Takes in a level from 0 to 1.
    mutating func hear(_ level: Double) {
        let level = level.isFinite ? min(1, level) : 0
        let part = max(0, (level - Self.quiet) / (1 - Self.quiet))
        heights.removeLast()
        heights.insert(Self.low + CGFloat(part) * (Self.high - Self.low), at: 0)
    }

    static func isVoice(_ level: Double) -> Bool { level > 0.45 }
}
