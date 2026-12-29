import SwiftUI

// MARK: - Pages

/// The strip at the top of a page: a large title over a print.
struct InkHeader: View {
    let title: [String]
    var subtitle: String?
    let art: InkArt
    static let height: CGFloat = 172

    init(_ title: String..., subtitle: String? = nil, art: InkArt) {
        self.title = title
        self.subtitle = subtitle
        self.art = art
    }

    var body: some View {
        let twoLines = title.count > 1
        ZStack(alignment: .topLeading) {
            InkPrintView(art: art)
            InkTitle(lines: title, size: twoLines ? 66 : 76, tracking: -0.055, leading: 0.84)
                .padding(.leading, 36)
                .padding(.top, twoLines ? 32 : 38)
            if let subtitle {
                Text(subtitle)
                    .ink(16, line: 21.6)
                    .foregroundStyle(Ink.soft)
                    .frame(maxWidth: 360, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.leading, 38)
                    .padding(.bottom, 20)
            }
        }
        .frame(height: Self.height - 3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .clipped()
        .overlay(alignment: .bottom) { InkRule(3).offset(y: 3) }
        .padding(.bottom, 3)
    }
}

extension InkTitle {
    init(lines: [String], size: CGFloat, tracking: CGFloat = -0.05, leading: CGFloat = 0.9) {
        self.lines = lines
        self.size = size
        self.tracking = tracking
        self.leading = leading
    }
}

/// A scrolling page: header first, then the content.
struct InkPage<Header: View, Content: View>: View {
    /// On wide windows the content stops growing here, so rows stay readable. Pages made of bands use the full width.
    let width: CGFloat
    @ViewBuilder let header: Header
    @ViewBuilder let content: Content

    init(width: CGFloat = 1000, @ViewBuilder header: () -> Header, @ViewBuilder content: () -> Content) {
        self.width = width
        self.header = header()
        self.content = content()
    }

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    VStack(alignment: .leading, spacing: 0) { content }
                        .frame(maxWidth: width, alignment: .leading)
                }
                // At least as high as the window, so a spacer can push something to the lower edge.
                .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .topLeading)
            }
            .inkScroll()
        }
        .background(Ink.paper)
    }
}

extension View {
    /// Pages run up to the top edge of the window. Newer systems would blur that edge, as if there were a toolbar.
    @ViewBuilder
    func inkScroll() -> some View {
        if #available(macOS 26.0, *) {
            scrollEdgeEffectHidden(true, for: .all)
        } else {
            self
        }
    }
}

extension View {
    /// A band of a page. The lines between bands run across the whole page, the content stops where it does on other pages.
    func inkBand(vertical: CGFloat) -> some View {
        padding(.horizontal, 36)
            .padding(.vertical, vertical)
            .frame(maxWidth: 1000, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A solid line. Three points between main areas, two between sections, one between rows.
struct InkRule: View {
    let thickness: CGFloat
    var color: Color

    init(_ thickness: CGFloat = 2, color: Color = Ink.ink) {
        self.thickness = thickness
        self.color = color
    }

    var body: some View {
        Rectangle().fill(color).frame(height: thickness)
    }

    static var row: InkRule { InkRule(1, color: Ink.line) }
}

// MARK: - Settings groups

/// A group of settings: its name on the left, the rows on the right.
struct InkGroup<Rows: View>: View {
    let title: String
    var note: String?
    var isFirst = false
    @ViewBuilder let rows: Rows

    init(_ title: String, note: String? = nil, isFirst: Bool = false, @ViewBuilder rows: () -> Rows) {
        self.title = title
        self.note = note
        self.isFirst = isFirst
        self.rows = rows()
    }

    var body: some View {
        VStack(spacing: 0) {
            if !isFirst { InkRule(2) }
            HStack(alignment: .top, spacing: 28) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).inkHeading().fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if let note { Text(note).inkNote().fixedSize(horizontal: false, vertical: true) }
                }
                .frame(width: 196, alignment: .leading)
                InkRows { rows }
            }
            .padding(.top, 24)
            .padding(.bottom, 20)
        }
    }
}

/// Stacks rows. Every row brings a thin line on top, and the first one is cut away.
struct InkRows<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, -1)
            .clipped()
    }
}

/// One setting: its name, an optional explanation, and the control on the right.
struct InkRow<Control: View>: View {
    let title: String
    var note: String?
    var info: InkInfo?
    var icon: InkIcon?
    @ViewBuilder let control: Control

    init(_ title: String, note: String? = nil, info: InkInfo? = nil, icon: InkIcon? = nil, @ViewBuilder control: () -> Control) {
        self.title = title
        self.note = note
        self.info = info
        self.icon = icon
        self.control = control()
    }

    var body: some View {
        VStack(spacing: 0) {
            InkRule.row
            HStack(spacing: 12) {
                if let icon { InkSymbol(icon) }
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 7) {
                        Text(title).inkLabel().fixedSize(horizontal: false, vertical: true)
                        if let info { InkInfoButton(info: info) }
                    }
                    if let note { Text(note).inkNote().fixedSize(horizontal: false, vertical: true) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                control
            }
            .padding(.vertical, note == nil ? 0 : 11)
            .frame(minHeight: 49)
        }
        .foregroundStyle(Ink.ink)
    }
}

extension InkRow where Control == AnyView {
    /// A setting that is switched on or off.
    init(_ title: String, note: String? = nil, info: InkInfo? = nil, isOn: Binding<Bool>, isEnabled: Bool = true) {
        self.init(title, note: note, info: info) {
            AnyView(
                Toggle(title, isOn: isOn)
                    .toggleStyle(.ink)
                    .disabled(!isEnabled)
            )
        }
    }
}

// MARK: - Info

struct InkInfo {
    var title: String?
    var message: String
    var link: URL?
}

/// A small "i" that opens an explanation.
struct InkInfoButton: View {
    let info: InkInfo
    var size: CGFloat = 16
    @State private var isShown = false
    @Environment(\.isOnPink) private var isOnPink
    @Environment(\.openURL) private var openURL

    var body: some View {
        Button { isShown.toggle() } label: {
            InkSymbol(.info, size: size).foregroundStyle(isOnPink ? Ink.onPink : isShown ? Ink.ink : Ink.soft)
        }
        .buttonStyle(InkBareStyle())
        .accessibilityLabel("More about this")
        .popover(isPresented: $isShown) {
            VStack(alignment: .leading, spacing: 6) {
                if let title = info.title { Text(title).inkSubheading() }
                Text(info.message).inkBody().fixedSize(horizontal: false, vertical: true)
                if let link = info.link {
                    Button("Learn more") { openURL(link) }
                        .buttonStyle(InkLinkStyle())
                        .padding(.top, 4)
                }
            }
            .foregroundStyle(Ink.ink)
            .inkOnPink(false)
            .frame(width: 270, alignment: .leading)
            .padding(18)
            .background(Ink.paper.scaleEffect(1.5))
        }
    }
}

// MARK: - Choices as cards

/// A card that can be chosen. The chosen one lies on a pink slab that slipped a little.
struct InkCard<Content: View>: View {
    let isOn: Bool
    var height: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .frame(height: height)
            .foregroundStyle(isOn ? Ink.onPink : Ink.ink)
            .inkOnPink(isOn)
            .background(isOn ? Ink.pink.offset(x: 6, y: 6) : nil)
            .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
    }
}

/// As high as its content, and scrolls once there is no more room. For content without text fields.
struct InkFit<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }.inkScroll()
        }
    }
}

extension View {
    /// A framed area with something printed behind it.
    func inkFrame(height: CGFloat? = nil) -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: height)
            .clipped()
            .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
    }

    /// Paper in the lower left corner of a framed area, cut off by a line at the top and on the right.
    func inkCornerSlip() -> some View {
        background(Ink.paper)
            .padding([.top, .trailing], 2)
            .background(Ink.ink)
    }
}

// MARK: - Flowing rows

/// Puts views next to each other and starts a new row when one is full.
struct InkFlow: Layout {
    var spacing: CGFloat = 10

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let places = arrange(subviews, width: proposal.width ?? .infinity)
        return CGSize(width: places.map(\.maxX).max() ?? 0, height: places.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, place) in zip(subviews, arrange(subviews, width: bounds.width)) {
            view.place(at: CGPoint(x: bounds.minX + place.minX, y: bounds.minY + place.minY), proposal: ProposedViewSize(place.size))
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [CGRect] {
        Self.rows(of: subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)) }, width: width, spacing: spacing)
    }

    static func rows(of sizes: [CGSize], width: CGFloat, spacing: CGFloat) -> [CGRect] {
        var places: [CGRect] = []
        var next = CGPoint.zero
        var rowHeight: CGFloat = 0
        for size in sizes {
            let fitted = CGSize(width: min(size.width, width), height: size.height)
            if next.x > 0, next.x + fitted.width > width {
                next = CGPoint(x: 0, y: next.y + rowHeight + spacing)
                rowHeight = 0
            }
            places.append(CGRect(origin: next, size: fitted))
            next.x += fitted.width + spacing
            rowHeight = max(rowHeight, fitted.height)
        }
        return places
    }
}

// MARK: - Empty states

/// A framed area with large words over a glow of dots, for when there is nothing yet.
struct InkEmpty<Extra: View>: View {
    let title: [String]
    var message: String?
    var size: CGFloat = 56
    var height: CGFloat = 500
    var glow: InkTone
    @ViewBuilder let extra: Extra

    init(_ title: String..., message: String? = nil, size: CGFloat = 56, height: CGFloat = 500, glow: InkTone = .glow(fromRight: 104, fromBottom: 116, reach: 290), @ViewBuilder extra: () -> Extra = { EmptyView() }) {
        self.title = title
        self.message = message
        self.size = size
        self.height = height
        self.glow = glow
        self.extra = extra()
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            glow
            VStack(alignment: .leading, spacing: 0) {
                InkTitle(lines: title, size: size, leading: 0.92)
                if let message {
                    Text(message)
                        .ink(16, line: 22)
                        .frame(maxWidth: 290, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 12)
                }
                Spacer(minLength: 12)
                extra
            }
            .padding(26)
        }
        .foregroundStyle(Ink.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: height)
        .clipped()
        .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
    }
}
