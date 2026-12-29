import CoreText
import SwiftUI

enum InkWeight: CGFloat {
    case regular = 400
    case medium = 500
    case semibold = 600
    case bold = 700
    case heavy = 800

    fileprivate var system: Font.Weight {
        switch self {
        case .regular: .regular
        case .medium: .medium
        case .semibold: .semibold
        case .bold: .bold
        case .heavy: .heavy
        }
    }
}

/// Bricolage Grotesque, bundled with the app under the SIL Open Font License.
enum InkFont {
    /// Line height the font asks for, as a share of its size.
    static let naturalLine: CGFloat = 1.2

    static func font(_ size: CGFloat, _ weight: InkWeight = .regular) -> Font {
        guard let font = coreText(size, weight) else { return .system(size: size, weight: weight.system) }
        return Font(font)
    }

    static func nsFont(_ size: CGFloat, _ weight: InkWeight = .regular) -> NSFont {
        coreText(size, weight).map { $0 as NSFont } ?? .systemFont(ofSize: size)
    }

    /// How much room a text takes when it wraps at a width, with every line as high as `line`.
    static func room(for text: String, size: CGFloat, weight: InkWeight = .regular, line: CGFloat, width: CGFloat) -> CGSize {
        let storage = NSTextStorage(string: text, attributes: [.font: nsFont(size, weight)])
        let container = NSTextContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        let layout = NSLayoutManager()
        layout.addTextContainer(container)
        storage.addLayoutManager(layout)
        layout.ensureLayout(for: container)
        var lines = 0
        layout.enumerateLineFragments(forGlyphRange: NSRange(location: 0, length: layout.numberOfGlyphs)) { _, _, _, _, _ in lines += 1 }
        // The empty line after a line break at the end, or the only line of an empty text.
        if layout.extraLineFragmentTextContainer != nil { lines += 1 }
        return CGSize(width: ceil(layout.usedRect(for: container).width), height: CGFloat(max(1, lines)) * line)
    }

    private static let descriptor: CTFontDescriptor? = {
        guard let url = Bundle.main.url(forResource: "BricolageGrotesque", withExtension: "ttf"),
              let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor] else { return nil }
        return descriptors.first
    }()

    private static let cache = NSCache<NSString, CTFont>()

    /// The font file holds every weight and optical size. The optical size follows the text size, as it does in the drawings.
    private static func coreText(_ size: CGFloat, _ weight: InkWeight) -> CTFont? {
        guard let descriptor else { return nil }
        let key = "\(size) \(weight.rawValue)" as NSString
        if let known = cache.object(forKey: key) { return known }
        let axes: [Int: CGFloat] = [
            axis("wght"): weight.rawValue,
            axis("opsz"): min(96, max(12, size)),
            axis("wdth"): 100,
        ]
        let attributes = [kCTFontVariationAttribute: axes] as CFDictionary
        let font = CTFontCreateWithFontDescriptor(CTFontDescriptorCreateCopyWithAttributes(descriptor, attributes), size, nil)
        cache.setObject(font, forKey: key)
        return font
    }

    private static func axis(_ tag: String) -> Int {
        tag.utf8.reduce(0) { $0 << 8 | Int($1) }
    }
}

extension View {
    /// Sets text in the app's typeface.
    /// - Parameters:
    ///   - tracking: Letter spacing as a share of the size.
    ///   - line: Line height in points. One line takes exactly this much height.
    func ink(_ size: CGFloat, _ weight: InkWeight = .regular, tracking: CGFloat = 0, line: CGFloat? = nil) -> some View {
        let extra = (line ?? size * InkFont.naturalLine) - size * InkFont.naturalLine
        return font(InkFont.font(size, weight))
            .tracking(tracking * size)
            .lineSpacing(max(0, extra))
            .padding(.vertical, extra / 2)
    }

    /// A section heading.
    func inkHeading() -> some View { ink(24, .heavy, tracking: -0.035, line: 28) }

    /// A heading inside a section.
    func inkSubheading() -> some View { ink(17, .bold, tracking: -0.015, line: 22) }

    /// The name of a setting or a row.
    func inkLabel() -> some View { ink(16, .semibold, tracking: -0.01, line: 21) }

    /// Running text.
    func inkBody() -> some View { ink(15, line: 21) }

    /// Soft ink for text that explains something. On pink it turns into the normal ink.
    func inkSoft() -> some View { modifier(InkSoft()) }

    /// An explanation in soft ink.
    func inkNote(_ size: CGFloat = 14) -> some View { ink(size, line: size * 1.4).modifier(InkSoft()) }

    /// A small caption above a field or a number.
    func inkCaption() -> some View { ink(14, .semibold, line: 18).modifier(InkSoft()) }

    /// Tells the text inside that it lies on pink, where soft ink would be hard to read.
    func inkOnPink(_ isOn: Bool = true) -> some View { environment(\.isOnPink, isOn) }
}

private struct InkSoft: ViewModifier {
    @Environment(\.isOnPink) private var isOnPink

    func body(content: Content) -> some View {
        content.foregroundStyle(isOnPink ? Ink.onPink : Ink.soft)
    }
}

private struct OnPinkKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// This part of the window lies on pink.
    var isOnPink: Bool {
        get { self[OnPinkKey.self] }
        set { self[OnPinkKey.self] = newValue }
    }
}

/// Large type set in fixed lines, tighter than SwiftUI sets wrapped text.
struct InkTitle: View {
    let lines: [String]
    let size: CGFloat
    var tracking: CGFloat = -0.05
    var leading: CGFloat = 0.9
    var alignment: HorizontalAlignment = .leading

    init(_ lines: String..., size: CGFloat, tracking: CGFloat = -0.05, leading: CGFloat = 0.9) {
        self.lines = lines
        self.size = size
        self.tracking = tracking
        self.leading = leading
    }

    /// A name of any length as a title. Long names get smaller, and very long ones lose their middle.
    static func fitting(_ name: String, width: CGFloat, sizes: [CGFloat] = [56, 44, 34, 26], limit: Int = 3) -> InkTitle {
        func lines(at size: CGFloat) -> [String] {
            let font = InkFont.nsFont(size, .heavy)
            return split(name, width: width) { ($0 as NSString).size(withAttributes: [.font: font, .kern: -0.05 * size]).width }
        }
        for size in sizes {
            let fitted = lines(at: size)
            if fitted.count <= limit { return InkTitle(lines: fitted, size: size, leading: 0.92) }
        }
        let size = sizes.last ?? 26
        let all = lines(at: size)
        return InkTitle(lines: all.prefix(limit - 1) + ["\u{2026}" + (all.last ?? "")], size: size, leading: 0.92)
    }

    /// Breaks a name into lines that fit: after a space, a dash or an underscore if there is one, inside a word if not.
    static func split(_ name: String, width: CGFloat, measure: (String) -> CGFloat) -> [String] {
        func fits(_ line: String) -> Bool { measure(line.trimmingCharacters(in: .whitespaces)) <= width }
        var parts = [""]
        for character in name {
            parts[parts.count - 1].append(character)
            if " -_".contains(character) { parts.append("") }
        }
        var lines: [String] = []
        var line = ""
        for part in parts {
            if fits(line + part) {
                line += part
                continue
            }
            lines.append(line)
            line = ""
            for character in part {
                if !line.isEmpty, !fits(line + String(character)) {
                    lines.append(line)
                    line = ""
                }
                line.append(character)
            }
        }
        lines.append(line)
        return lines.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    var body: some View {
        VStack(alignment: alignment, spacing: 0) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(InkFont.font(size, .heavy))
                    .tracking(tracking * size)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    // Only a narrow window may shrink the text, not the tight line height.
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(height: size * leading)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lines.joined(separator: " "))
        .accessibilityAddTraits(.isHeader)
    }
}
