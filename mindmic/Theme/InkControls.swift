import SwiftUI

// MARK: - Buttons

enum InkButtonKind {
    /// Solid ink, for the main action.
    case filled
    /// A two point outline, for everything else.
    case outlined
    /// An outline in the button text colour, for use on solid ink.
    case onInk
    /// Solid in the button text colour, for the main action on solid ink.
    case filledOnInk
}

enum InkButtonSize {
    case huge, large, medium, small

    var height: CGFloat {
        switch self {
        case .huge: 54
        case .large: 44
        case .medium: 36
        case .small: 32
        }
    }

    fileprivate var padding: CGFloat {
        switch self {
        case .huge: 26
        case .large: 20
        case .medium: 14
        case .small: 11
        }
    }

    fileprivate var text: CGFloat {
        switch self {
        case .huge: 19
        case .large: 16
        case .medium: 15
        case .small: 14
        }
    }

    fileprivate var icon: CGFloat {
        switch self {
        case .huge, .large: 18
        case .medium: 16
        case .small: 15
        }
    }

    fileprivate var gap: CGFloat { self == .small ? 7 : 9 }
}

struct InkButtonStyle: ButtonStyle {
    var kind: InkButtonKind = .filled
    var size: InkButtonSize = .large
    /// As wide as it is high, for a single icon.
    var square = false
    var height: CGFloat?
    var fillsWidth = false

    func makeBody(configuration: Configuration) -> some View {
        Face(style: self, configuration: configuration)
    }

    private struct Face: View {
        let style: InkButtonStyle
        let configuration: Configuration
        @InkEnabled private var isEnabled
        @Environment(\.isOnPink) private var isOnPink
        @State private var isHovered = false

        var body: some View {
            let height = style.height ?? style.size.height
            configuration.label
                .font(InkFont.font(style.size.text, .bold))
                .tracking(-0.01 * style.size.text)
                .lineLimit(1)
                .padding(.horizontal, style.square ? 0 : style.size.padding)
                .frame(width: style.square ? height : nil, height: height)
                .frame(maxWidth: style.fillsWidth ? .infinity : nil)
                .foregroundStyle(text)
                .background(background)
                .overlay { if let outline { Rectangle().strokeBorder(outline, lineWidth: 2) } }
                .contentShape(Rectangle())
                .opacity(isEnabled || style.kind == .filled ? 1 : 0.35)
                .offset(y: configuration.isPressed ? 1 : 0)
                .onHover { isHovered = $0 }
        }

        private var isActive: Bool { isEnabled && (isHovered || configuration.isPressed) }

        private var background: Color {
            // On pink, a button under the pointer turns into paper instead.
            if isActive { return isOnPink ? Ink.paper : Ink.pink }
            switch style.kind {
            case .filled: return isEnabled ? Ink.ink : Ink.off
            case .outlined, .onInk: return .clear
            case .filledOnInk: return Ink.onInk
            }
        }

        private var text: Color {
            if isActive { return isOnPink ? Ink.ink : Ink.onPink }
            switch style.kind {
            case .filled: return isEnabled ? Ink.onInk : Ink.paper
            case .outlined: return isOnPink ? Ink.onPink : Ink.ink
            case .onInk: return Ink.onInk
            case .filledOnInk: return Ink.ink
            }
        }

        private var outline: Color? {
            switch style.kind {
            case .filled, .filledOnInk: nil
            case .outlined: isOnPink && !isActive ? Ink.onPink : Ink.ink
            case .onInk: isActive ? Ink.pink : Ink.onInk
            }
        }
    }
}

/// A button with an optional icon and text. Without text it is square, and the name is still read out and shown on hover.
struct InkButton: View {
    private let title: String
    private let icon: InkIcon?
    private let showsTitle: Bool
    private var style: InkButtonStyle
    private let action: () -> Void

    init(_ title: String, icon: InkIcon? = nil, kind: InkButtonKind = .filled, size: InkButtonSize = .large, height: CGFloat? = nil, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.action = action
        showsTitle = true
        style = InkButtonStyle(kind: kind, size: size, height: height)
    }

    /// A square button that only shows an icon.
    init(icon: InkIcon, name: String, kind: InkButtonKind = .outlined, size: InkButtonSize = .medium, height: CGFloat? = nil, action: @escaping () -> Void) {
        title = name
        self.icon = icon
        self.action = action
        showsTitle = false
        style = InkButtonStyle(kind: kind, size: size, square: true, height: height)
    }

    var body: some View {
        if showsTitle {
            Button(action: action) {
                HStack(spacing: style.size.gap) {
                    if let icon { InkSymbol(icon, size: style.size.icon) }
                    Text(title)
                }
            }
            .buttonStyle(style)
            .fixedSize()
        } else {
            Button(action: action) {
                InkSymbol(icon ?? .more, size: style.size.icon)
            }
            .buttonStyle(style)
            .accessibilityLabel(title)
            .help(title)
        }
    }
}

/// Underlined text that opens something.
struct InkLinkStyle: ButtonStyle {
    var size: CGFloat = 15
    var color = Ink.ink

    func makeBody(configuration: Configuration) -> some View {
        Face(size: size, color: color, configuration: configuration)
    }

    private struct Face: View {
        let size: CGFloat
        let color: Color
        let configuration: Configuration
        @InkEnabled private var isEnabled
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .font(InkFont.font(size, .semibold))
                .underline()
                .background(isHovered && isEnabled ? Ink.pink : .clear)
                .foregroundStyle(isHovered && isEnabled ? Ink.onPink : color)
                .opacity(isEnabled ? 1 : 0.5)
                .contentShape(Rectangle())
                .onHover { isHovered = $0 }
        }
    }
}

/// A button that is drawn entirely by its label, for tiles, cards and rows.
struct InkBareStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

/// A small solid cross in the corner of a tile, to take it away.
struct InkCornerCross: View {
    let name: String
    var size: CGFloat = 22
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            InkSymbol(.cross, size: size / 2, weight: 3)
                .frame(width: size, height: size)
                .foregroundStyle(isHovered ? Ink.onPink : Ink.onInk)
                .background(isHovered ? Ink.pink : Ink.ink)
                .overlay { if isHovered { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) } }
        }
        .buttonStyle(InkBareStyle())
        .onHover { isHovered = $0 }
        .accessibilityLabel(name)
        .help(name)
    }
}

// MARK: - Switch, checkbox, radio

/// A square switch. Its label is read out but not drawn, because the row next to it already shows it.
struct InkSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Face(configuration: configuration)
    }

    private struct Face: View {
        let configuration: Configuration
        @InkEnabled private var isEnabled
        @Environment(\.isOnPink) private var isOnPink
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            let line = isOnPink ? Ink.onPink : Ink.ink
            Button {
                withAnimation(reduceMotion ? nil : .snappy(duration: 0.16)) { configuration.isOn.toggle() }
            } label: {
                Rectangle()
                    .fill(configuration.isOn ? line : .clear)
                    .strokeBorder(line, lineWidth: 2)
                    .frame(width: 16, height: 16)
                    .padding(5)
                    .frame(width: 46, height: 26, alignment: configuration.isOn ? .trailing : .leading)
                    .background(configuration.isOn ? Ink.hot : Ink.paper)
                    .overlay { Rectangle().strokeBorder(line, lineWidth: 2) }
            }
            .buttonStyle(InkBareStyle())
            .opacity(isEnabled ? 1 : 0.4)
            .accessibilityRepresentation {
                Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.switch)
            }
        }
    }
}

struct InkCheckboxStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Face(configuration: configuration)
    }

    private struct Face: View {
        let configuration: Configuration
        @InkEnabled private var isEnabled

        var body: some View {
            Button { configuration.isOn.toggle() } label: {
                HStack(spacing: 12) {
                    InkCheckbox(isOn: configuration.isOn)
                    configuration.label
                }
            }
            .buttonStyle(InkBareStyle())
            .opacity(isEnabled ? 1 : 0.4)
            .accessibilityRepresentation {
                Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.checkbox)
            }
        }
    }
}

struct InkCheckbox: View {
    let isOn: Bool

    var body: some View {
        ZStack {
            Rectangle().fill(isOn ? Ink.pink : .clear)
            Rectangle().strokeBorder(Ink.ink, lineWidth: 2)
            if isOn { InkSymbol(.tick, size: 14, weight: 3).foregroundStyle(Ink.onPink) }
        }
        .frame(width: 22, height: 22)
    }
}

struct InkRadio: View {
    let isOn: Bool

    var body: some View {
        ZStack {
            Circle().strokeBorder(Ink.ink, lineWidth: 2)
            if isOn { Circle().fill(Ink.hot).frame(width: 12, height: 12) }
        }
        .frame(width: 22, height: 22)
    }
}

extension ToggleStyle where Self == InkSwitchStyle {
    static var ink: InkSwitchStyle { InkSwitchStyle() }
}

extension ToggleStyle where Self == InkCheckboxStyle {
    static var inkCheckbox: InkCheckboxStyle { InkCheckboxStyle() }
}

// MARK: - Menus and fields

/// The closed state of a menu: a box with the current value and two arrows.
struct InkMenuBox<Label: View>: View {
    var height: CGFloat = 40
    var isOpen = false
    @ViewBuilder let label: Label
    @InkEnabled private var isEnabled
    @State private var isHovered = false

    var body: some View {
        let isActive = isEnabled && (isHovered || isOpen)
        HStack(spacing: 0) {
            label
                .font(InkFont.font(15, .semibold))
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 8)
            InkSymbol(.upDown, size: 16)
        }
        .padding(.leading, 14)
        .padding(.trailing, 10)
        .frame(height: height)
        .foregroundStyle(isActive ? Ink.onPink : Ink.ink)
        .background(isActive ? Ink.pink : .clear)
        .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
        .contentShape(Rectangle())
        .opacity(isEnabled ? 1 : 0.4)
        .onHover { isHovered = $0 }
    }
}

private struct InkFieldBox: ViewModifier {
    var height: CGFloat?
    var focused: Bool
    @InkEnabled private var isEnabled

    func body(content: Content) -> some View {
        content
            .textFieldStyle(.plain)
            .foregroundStyle(Ink.ink)
            .frame(height: height)
            .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
            .overlay { if focused { Rectangle().inset(by: 2).strokeBorder(Ink.hot, lineWidth: 2) } }
            .opacity(isEnabled ? 1 : 0.5)
    }
}

/// One line of editable text in a box, with an optional icon in front.
struct InkField: View {
    let prompt: String
    @Binding var text: String
    var icon: InkIcon?
    var isSecure = false
    /// The field is ready to type in as soon as it appears, for the first field of a sheet.
    var startsFocused = false
    /// Larger, for the name of what is being edited.
    var isTitle = false
    var width: CGFloat?
    var onSubmit: () -> Void = {}
    @FocusState private var isFocused: Bool

    init(_ prompt: String, text: Binding<String>, icon: InkIcon? = nil, isSecure: Bool = false, startsFocused: Bool = false, isTitle: Bool = false, width: CGFloat? = nil, onSubmit: @escaping () -> Void = {}) {
        self.prompt = prompt
        _text = text
        self.icon = icon
        self.isSecure = isSecure
        self.startsFocused = startsFocused
        self.isTitle = isTitle
        self.width = width
        self.onSubmit = onSubmit
    }

    var body: some View {
        HStack(spacing: 10) {
            if let icon { InkSymbol(icon, size: 18) }
            Group {
                if isSecure {
                    SecureField(prompt, text: $text, prompt: Text(prompt).foregroundStyle(Ink.placeholder))
                } else {
                    TextField(prompt, text: $text, prompt: Text(prompt).foregroundStyle(Ink.placeholder))
                }
            }
            .font(isTitle ? InkFont.font(24, .heavy) : InkFont.font(15))
            .focused($isFocused)
            .onSubmit(onSubmit)
        }
        .padding(.horizontal, 14)
        .modifier(InkFieldBox(height: isTitle ? 52 : 40, focused: isFocused))
        .frame(width: width)
        .contentShape(Rectangle())
        .onTapGesture { isFocused = true }
        .onAppear { if startsFocused { isFocused = true } }
    }
}

/// Something that can be read and copied but not changed, in the same box as a field.
struct InkValue: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .ink(15)
            .lineLimit(1)
            .truncationMode(.middle)
            .textSelection(.enabled)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(InkFieldBox(height: 40, focused: false))
    }
}

/// A whole number in a box, from zero up.
struct InkNumberField: View {
    let name: String
    @Binding var value: Int
    var width: CGFloat
    @FocusState private var isFocused: Bool

    private static let formatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .none
        formatter.minimum = 0
        return formatter
    }()

    var body: some View {
        TextField(name, value: $value, formatter: Self.formatter)
            .labelsHidden()
            .font(InkFont.font(15))
            .focused($isFocused)
            .padding(.horizontal, 14)
            .modifier(InkFieldBox(height: 40, focused: isFocused))
            .frame(width: width)
            .accessibilityLabel(name)
    }
}

/// Several lines of editable text in a box.
struct InkEditor: View {
    let name: String
    @Binding var text: String
    var size: CGFloat = 16
    @FocusState private var isFocused: Bool

    var body: some View {
        TextEditor(text: $text)
            .font(InkFont.font(size))
            .lineSpacing(size * 0.3)
            .scrollContentBackground(.hidden)
            .padding(.horizontal, 11)
            .padding(.vertical, 12)
            .focused($isFocused)
            .modifier(InkFieldBox(focused: isFocused))
            .accessibilityLabel(name)
    }
}

// MARK: - Tabs, tags, keys

struct InkTabs<Value: Hashable>: View {
    let options: [(value: Value, title: String)]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                let isOn = option.value == selection
                Button { selection = option.value } label: {
                    // The hidden bold copy keeps the width the same when the selection moves.
                    Text(option.title)
                        .font(InkFont.font(15, .heavy))
                        .hidden()
                        .overlay { Text(option.title).font(InkFont.font(15, isOn ? .heavy : .semibold)).fixedSize() }
                        .padding(.horizontal, 15)
                        .frame(height: 34)
                        .foregroundStyle(isOn ? Ink.onPink : Ink.ink)
                        .background(isOn ? Ink.pink : .clear)
                }
                .buttonStyle(InkBareStyle())
                .accessibilityAddTraits(isOn ? .isSelected : [])
                .overlay(alignment: .leading) {
                    if index > 0 { Rectangle().fill(Ink.ink).frame(width: 2) }
                }
            }
        }
        .padding(2)
        .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
        .fixedSize()
    }
}

/// Says in words whether something is connected, with a green dot or an empty ring in front.
struct InkStatus: View {
    let text: String
    let isOn: Bool

    init(_ text: String, isOn: Bool) {
        self.text = text
        self.isOn = isOn
    }

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(isOn ? Ink.green : .clear)
                .strokeBorder(isOn ? Ink.green : Ink.ink, lineWidth: 2)
                .frame(width: 11, height: 11)
            Text(text).ink(15, .bold, line: 20)
        }
        .accessibilityElement(children: .combine)
    }
}

struct InkTag: View {
    enum Kind { case pink, outline, solid }
    let text: String
    var kind: Kind = .pink
    @Environment(\.isOnPink) private var isOnPink

    init(_ text: String, _ kind: Kind = .pink) {
        self.text = text
        self.kind = kind
    }

    var body: some View {
        let line = isOnPink ? Ink.onPink : Ink.ink
        Text(text)
            .ink(13, .bold, line: 18)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .foregroundStyle(kind == .pink ? Ink.onPink : kind == .solid ? Ink.onInk : line)
            .background(kind == .pink ? Ink.pink : kind == .solid ? Ink.ink : .clear)
            .overlay { if kind == .outline { Rectangle().strokeBorder(line, lineWidth: 1.5) } }
    }
}

/// Keys of a shortcut, drawn as key caps.
struct InkKeys: View {
    let keys: [String]

    /// Splits a shortcut such as "⌥⇧V" into its keys. The name of the main key stays together.
    static func caps(in shortcut: String) -> [String] {
        let modifiers = shortcut.prefix { "⌃⌥⇧⌘".contains($0) }
        let key = shortcut.dropFirst(modifiers.count)
        return modifiers.map { String($0) } + (key.isEmpty ? [] : [String(key)])
    }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(keys.enumerated()), id: \.offset) { _, key in
                Text(key)
                    .font(InkFont.font(15, .bold))
                    .padding(.horizontal, 7)
                    .padding(.bottom, 2)
                    .frame(minWidth: 30)
                    .frame(height: 30)
                    .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
                    .overlay(alignment: .bottom) { Rectangle().fill(Ink.ink).frame(height: 4) }
            }
        }
        .foregroundStyle(Ink.ink)
        .fixedSize()
        .accessibilityElement(children: .combine)
    }
}

/// Progress as solid pink filling a strip of dots.
struct InkProgressBar: View {
    let value: Double
    var height: CGFloat = 14

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                InkTone(spacing: height / 2) { _, _ in 0.34 }
                Rectangle().fill(Ink.hot).frame(width: proxy.size.width * min(1, max(0, value)))
            }
        }
        .frame(height: height)
        .clipped()
        .accessibilityElement()
        .accessibilityValue(Text(min(1, max(0, value)), format: .percent.precision(.fractionLength(0))))
    }
}

/// Five dots that fill one after the other while something is going on.
struct InkBusyDots: View {
    var size: CGFloat = 6
    var spacing: CGFloat = 4
    var on = Ink.hot
    var off = Ink.track
    /// The first dots are smaller, like a halftone that gets darker.
    var grows = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.22)) { timeline in
            let step = Int(timeline.date.timeIntervalSinceReferenceDate / 0.22) % 6
            HStack(spacing: spacing) {
                ForEach(0..<5, id: \.self) { index in
                    let dot = grows ? size * min(1, 0.45 + 0.28 * CGFloat(index)) : size
                    Circle()
                        .fill(reduceMotion || index < step ? on : off)
                        .frame(width: dot, height: dot)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
