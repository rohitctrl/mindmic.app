import SwiftUI

// Menus drawn like the rest of the app. A menu opens in a small window of its own, so it can reach past the edge of
// the app's window. It works like a menu of the system: arrows, Return, Escape, typing, and a click outside closes it.

// MARK: - What is in a menu

struct InkMenuItem {
    let title: String
    var icon: InkIcon?
    /// A short word in a tag at the end of the row.
    var mark: String?
    var isOn = false
    let action: () -> Void

    init(_ title: String, icon: InkIcon? = nil, mark: String? = nil, isOn: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.mark = mark
        self.isOn = isOn
        self.action = action
    }
}

struct InkMenuSection {
    var title: String?
    var items: [InkMenuItem]

    init(_ title: String? = nil, _ items: [InkMenuItem]) {
        self.title = title
        self.items = items
    }
}

/// Shows only the items with a certain mark.
struct InkMenuFilter {
    let mark: String

    static let free = InkMenuFilter(mark: "Free")
}

/// One of the values of an `InkPicker`.
struct InkOption<Value: Hashable> {
    let value: Value
    let title: String
    var icon: InkIcon?
    var mark: String?

    init(_ value: Value, _ title: String, icon: InkIcon? = nil, mark: String? = nil) {
        self.value = value
        self.title = title
        self.icon = icon
        self.mark = mark
    }
}

extension InkMenuSection {
    /// A section to pick one value from.
    static func choices<Value>(_ options: [InkOption<Value>], selection: Binding<Value>) -> InkMenuSection {
        InkMenuSection(nil, options.map { option in
            InkMenuItem(option.title, icon: option.icon, mark: option.mark, isOn: option.value == selection.wrappedValue) {
                selection.wrappedValue = option.value
            }
        })
    }
}

/// The rows of an open menu, and which of them is highlighted.
struct InkMenuList {
    struct Row: Identifiable {
        let id: Int
        let item: InkMenuItem
    }

    struct Group: Identifiable {
        let id: Int
        let title: String?
        let rows: [Row]
    }

    let sections: [InkMenuSection]
    var filter: InkMenuFilter? { didSet { settle() } }
    var search = "" { didSet { settle() } }
    /// The id of the highlighted row.
    var highlighted: Int?

    init(sections: [InkMenuSection]) {
        self.sections = sections.filter { !$0.items.isEmpty }
        highlighted = rows.first { $0.item.isOn }?.id
    }

    var groups: [Group] {
        let words = search.split(whereSeparator: \.isWhitespace)
        var id = 0
        return sections.enumerated().compactMap { index, section in
            var rows: [Row] = []
            for item in section.items {
                defer { id += 1 }
                if let filter, item.mark != filter.mark { continue }
                guard words.allSatisfy({ item.title.localizedStandardContains($0) }) else { continue }
                rows.append(Row(id: id, item: item))
            }
            return rows.isEmpty ? nil : Group(id: index, title: section.title, rows: rows)
        }
    }

    var rows: [Row] { groups.flatMap(\.rows) }

    func count(_ filter: InkMenuFilter?) -> Int {
        sections.reduce(0) { sum, section in sum + section.items.count { filter == nil || $0.mark == filter?.mark } }
    }

    /// Goes up or down, and stops at the ends.
    mutating func move(_ steps: Int) {
        let ids = rows.map(\.id)
        guard !ids.isEmpty else { return }
        guard let highlighted, let index = ids.firstIndex(of: highlighted) else {
            self.highlighted = steps > 0 ? ids.first : ids.last
            return
        }
        self.highlighted = ids[min(max(index + steps, 0), ids.count - 1)]
    }

    /// Goes to the first row that starts with the typed letters.
    mutating func jump(to typed: String) {
        let row = rows.first { $0.item.title.range(of: typed, options: [.anchored, .caseInsensitive, .diacriticInsensitive]) != nil }
        if let row { highlighted = row.id }
    }

    /// Keeps the highlight on a row that is still there.
    private mutating func settle() {
        let rows = rows
        if let highlighted, rows.contains(where: { $0.id == highlighted }), search.isEmpty { return }
        highlighted = search.isEmpty ? rows.first { $0.item.isOn }?.id : rows.first?.id
    }
}

// MARK: - Size and place

enum InkMenuLayout {
    static let row: CGFloat = 34
    static let title: CGFloat = 30
    static let border: CGFloat = 2
    static let inset: CGFloat = 4
    static let field: CGFloat = 40
    static let tabs: CGFloat = 38
    static let gap: CGFloat = 8
    /// Longer lists scroll.
    static let longestList: CGFloat = 350
    /// Longer menus get a search field.
    static let mostWithoutSearch = 20

    static func header(search: Bool, filters: Bool) -> CGFloat {
        guard search || filters else { return 0 }
        return gap * 2 + (search ? field : 0) + (filters ? tabs : 0) + (search && filters ? gap : 0) + border
    }

    static func list(_ sections: [InkMenuSection]) -> CGFloat {
        let rows = sections.reduce(0) { $0 + CGFloat($1.items.count) * row + ($1.title == nil ? 0 : title) }
        return rows + CGFloat(max(0, sections.count - 1)) * (inset * 2 + 1) + inset * 2
    }

    static func width(_ sections: [InkMenuSection]) -> CGFloat {
        let font = InkFont.nsFont(15, .semibold), small = InkFont.nsFont(13, .bold)
        func wide(_ text: String, _ font: NSFont) -> CGFloat { ceil((text as NSString).size(withAttributes: [.font: font]).width) }
        let items = sections.flatMap(\.items)
        let widest = items.map { item in
            wide(item.title, font) + (item.icon == nil ? 0 : 27) + (item.mark.map { wide($0, small) + 26 } ?? 0)
        }.max() ?? 0
        return min(460, max(150, widest + (items.contains(where: \.isOn) ? 26 : 0) + 42))
    }

    /// Where a menu goes: under its control, or over it when there is more room there. In screen coordinates, so up is more.
    static func frame(for size: CGSize, at anchor: CGRect, window: CGRect, screen: CGRect) -> CGRect {
        let margin: CGFloat = 8
        // The borders of the control and the menu lie on each other.
        let overlap = anchor.height > 0 ? border : 0
        let below = anchor.minY + overlap - screen.minY - margin
        let above = screen.maxY - anchor.maxY + overlap - margin
        let goesDown = below >= size.height || below >= above
        let height = min(size.height, goesDown ? below : above)
        let y = goesDown ? anchor.minY + overlap - height : anchor.maxY - overlap
        var x = anchor.minX
        // A menu that would stick out of the window lines up with the other edge of its control.
        if anchor.width > 0, x + size.width > window.maxX - margin { x = anchor.maxX - size.width }
        x = max(screen.minX + margin, min(x, screen.maxX - margin - size.width))
        return CGRect(x: x, y: y, width: size.width, height: height)
    }
}

// MARK: - The open menu

@MainActor
private final class InkMenuModel: ObservableObject {
    @Published var list: InkMenuList
    let title: String
    let filters: [InkMenuFilter]
    let hasSearch: Bool
    let hasTicks: Bool
    /// Changes when the list should scroll to the highlighted row.
    @Published private(set) var scrolls = 0
    var choose: (InkMenuItem) -> Void = { _ in }
    private var pointer = NSEvent.mouseLocation
    private var typed = ""
    private var lastTyped = Date.distantPast

    init(title: String, sections: [InkMenuSection], filters: [InkMenuFilter]) {
        self.title = title
        let list = InkMenuList(sections: sections)
        self.list = list
        self.filters = filters.filter { list.count($0) > 0 }
        hasSearch = list.rows.count > InkMenuLayout.mostWithoutSearch
        hasTicks = list.rows.contains { $0.item.isOn }
    }

    /// Rows that scroll under a resting pointer do not take the highlight.
    func hover(_ id: Int) {
        guard NSEvent.mouseLocation != pointer else { return }
        pointer = NSEvent.mouseLocation
        list.highlighted = id
    }

    func move(_ steps: Int) {
        pointer = NSEvent.mouseLocation
        list.move(steps)
        scrolls += 1
    }

    func type(_ letters: String) {
        typed = Date.now.timeIntervalSince(lastTyped) < 1 ? typed + letters : letters
        lastTyped = .now
        pointer = NSEvent.mouseLocation
        list.jump(to: typed)
        scrolls += 1
    }

    func chooseHighlighted() {
        if let row = list.rows.first(where: { $0.id == list.highlighted }) { choose(row.item) }
    }
}

private struct InkMenuFace: View {
    @ObservedObject var model: InkMenuModel
    @State private var filter = 0

    var body: some View {
        VStack(spacing: 0) {
            if model.hasSearch || !model.filters.isEmpty {
                VStack(alignment: .leading, spacing: InkMenuLayout.gap) {
                    if model.hasSearch {
                        InkField("Search", text: $model.list.search, icon: .search, startsFocused: true)
                    }
                    if !model.filters.isEmpty {
                        InkTabs(options: [(0, "All \(model.list.count(nil))")] + model.filters.enumerated().map { index, filter in
                            (index + 1, "\(filter.mark) \(model.list.count(filter))")
                        }, selection: $filter)
                    }
                }
                .padding(InkMenuLayout.gap)
                .frame(maxWidth: .infinity, alignment: .leading)
                InkRule(2)
            }
            rows
        }
        .foregroundStyle(Ink.ink)
        .padding(InkMenuLayout.border)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Ink.paper)
        .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: InkMenuLayout.border) }
        .onChange(of: filter) { model.list.filter = filter == 0 ? nil : model.filters[filter - 1] }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(model.title)
    }

    private var rows: some View {
        ScrollViewReader { reader in
            ScrollView {
                let groups = model.list.groups
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(groups) { group in
                        if group.id != groups.first?.id {
                            InkRule.row.padding(.vertical, InkMenuLayout.inset)
                        }
                        if let title = group.title {
                            Text(title).inkCaption()
                                .padding(.leading, 12)
                                .frame(height: InkMenuLayout.title)
                                .accessibilityAddTraits(.isHeader)
                        }
                        ForEach(group.rows) { row in
                            InkMenuRow(item: row.item, isHighlighted: row.id == model.list.highlighted, hasTicks: model.hasTicks) {
                                model.choose(row.item)
                            }
                            .onHover { if $0 { model.hover(row.id) } }
                            .id(row.id)
                        }
                    }
                }
                .padding(.vertical, InkMenuLayout.inset)
                if groups.isEmpty {
                    Text("Nothing found").inkNote().padding(.vertical, 14)
                }
            }
            .inkScroll()
            .onAppear { reader.scrollTo(model.list.highlighted, anchor: .center) }
            .onChange(of: model.scrolls) { reader.scrollTo(model.list.highlighted) }
            .onChange(of: model.list.search) { reader.scrollTo(model.list.highlighted ?? model.list.rows.first?.id) }
            // A new list starts at the top, or at the chosen row.
            .id(model.list.filter?.mark)
        }
    }
}

private struct InkMenuRow: View {
    let item: InkMenuItem
    let isHighlighted: Bool
    let hasTicks: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if hasTicks {
                    InkSymbol(.tick, size: 16, weight: 2.6).opacity(item.isOn ? 1 : 0)
                }
                if let icon = item.icon { InkSymbol(icon, size: 17) }
                Text(item.title)
                    .font(InkFont.font(15, item.isOn ? .heavy : .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 0)
                if let mark = item.mark { InkTag(mark, .outline) }
            }
            .padding(.horizontal, 12)
            .frame(height: InkMenuLayout.row)
            .foregroundStyle(isHighlighted ? Ink.onPink : Ink.ink)
            .inkOnPink(isHighlighted)
            .background(isHighlighted ? Ink.pink : .clear)
        }
        .buttonStyle(InkBareStyle())
        .accessibilityLabel(item.mark.map { "\(item.title), \($0)" } ?? item.title)
        .accessibilityAddTraits(item.isOn ? .isSelected : [])
    }
}

private final class InkMenuPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

/// Opens menus, one at a time.
@MainActor
final class InkMenuPresenter {
    static let shared = InkMenuPresenter()

    private var panel: InkMenuPanel?
    private var monitor: Any?
    private var observers: [NSObjectProtocol] = []
    private var onClose: () -> Void = {}

    /// Opens a menu at a place on the screen.
    func open(_ title: String, sections: [InkMenuSection], filters: [InkMenuFilter] = [], at anchor: CGRect, in window: NSWindow, onClose: @escaping () -> Void = {}) {
        close()
        let model = InkMenuModel(title: title, sections: sections, filters: filters)
        guard !model.list.sections.isEmpty else { return onClose() }

        let height = InkMenuLayout.header(search: model.hasSearch, filters: !model.filters.isEmpty)
            + min(InkMenuLayout.longestList, InkMenuLayout.list(model.list.sections)) + InkMenuLayout.border * 2
        let size = CGSize(width: max(anchor.width, InkMenuLayout.width(model.list.sections)), height: height)
        let screen = NSScreen.screens.first { $0.frame.contains(CGPoint(x: anchor.midX, y: anchor.midY)) } ?? window.screen
        let frame = InkMenuLayout.frame(for: size, at: anchor, window: window.frame, screen: screen?.visibleFrame ?? window.frame)

        let panel = InkMenuPanel(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.hasShadow = true
        panel.animationBehavior = .none
        panel.appearance = window.effectiveAppearance
        panel.title = title
        let host = NSHostingView(rootView: InkMenuFace(model: model))
        host.sizingOptions = []
        panel.contentView = host
        panel.setFrame(frame, display: false)

        self.panel = panel
        self.onClose = onClose
        model.choose = { [weak self] item in
            self?.close(returningTo: window)
            // The menu is gone before an action opens something else.
            DispatchQueue.main.async(execute: item.action)
        }
        window.addChildWindow(panel, ordered: .above)
        panel.makeKeyAndOrderFront(nil)
        watch(panel, over: window, model: model)
    }

    func close(returningTo window: NSWindow? = nil) {
        guard let panel else { return }
        self.panel = nil
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        panel.parent?.removeChildWindow(panel)
        panel.orderOut(nil)
        window?.makeKey()
        onClose()
        onClose = {}
    }

    private func watch(_ panel: InkMenuPanel, over window: NSWindow, model: InkMenuModel) {
        let center = NotificationCenter.default
        for (name, object) in [(NSWindow.didResignKeyNotification, panel as NSWindow), (NSWindow.willCloseNotification, window)] {
            observers.append(center.addObserver(forName: name, object: object, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.close() }
            })
        }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel]) { [weak self, weak panel, weak window] event in
            MainActor.assumeIsolated {
                guard let self, let panel, self.panel === panel else { return event }
                if event.type == .keyDown { return self.handle(event, panel: panel, window: window, model: model) ? nil : event }
                if event.window === panel { return event }
                // A click outside only closes the menu, and nothing under it scrolls away.
                if event.type != .scrollWheel { self.close(returningTo: window) }
                return nil
            }
        }
    }

    /// Whether the menu used the key.
    private func handle(_ event: NSEvent, panel: NSPanel, window: NSWindow?, model: InkMenuModel) -> Bool {
        // Letters that are still being put together belong to the search field.
        if (panel.firstResponder as? NSTextView)?.hasMarkedText() == true { return false }
        guard event.modifierFlags.isDisjoint(with: [.command, .control, .option]) else { return false }
        switch event.keyCode {
        case 125: model.move(1)
        case 126: model.move(-1)
        case 121: model.move(9)
        case 116: model.move(-9)
        case 36, 76: model.chooseHighlighted()
        case 53, 48: close(returningTo: window)
        case 49 where !model.hasSearch: model.chooseHighlighted()
        default:
            guard !model.hasSearch, let letters = event.characters, letters.allSatisfy({ $0.isLetter || $0.isNumber || $0.isPunctuation }) else { return false }
            model.type(letters)
        }
        return true
    }
}

// MARK: - What opens a menu

/// Knows where on the screen a control is.
@MainActor
private final class InkPlace {
    weak var view: NSView?

    var frame: (rect: CGRect, window: NSWindow)? {
        guard let view, let window = view.window else { return nil }
        return (window.convertToScreen(view.convert(view.bounds, to: nil)), window)
    }
}

private struct InkPlaceFinder: NSViewRepresentable {
    let place: InkPlace

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        place.view = view
        return view
    }

    func updateNSView(_ view: NSView, context: Context) { place.view = view }
}

/// A button that opens a menu. It takes the button style around it.
struct InkMenuButton<Label: View>: View {
    let title: String
    var filters: [InkMenuFilter] = []
    let sections: () -> [InkMenuSection]
    @ViewBuilder let label: (_ isOpen: Bool) -> Label
    @State private var isOpen = false
    @State private var place = InkPlace()

    var body: some View {
        Button {
            guard let (rect, window) = place.frame else { return }
            isOpen = true
            InkMenuPresenter.shared.open(title, sections: sections(), filters: filters, at: rect, in: window) { isOpen = false }
        } label: {
            label(isOpen)
        }
        .background { InkPlaceFinder(place: place) }
        .onDisappear { if isOpen { InkMenuPresenter.shared.close() } }
        .accessibilityLabel(title)
        .accessibilityHint("Opens a menu")
    }
}

/// A menu that opens from an `InkMenuBox`.
struct InkMenu: View {
    let title: String
    let value: String
    var width: CGFloat?
    var height: CGFloat = 40
    var filters: [InkMenuFilter] = []
    let sections: () -> [InkMenuSection]

    var body: some View {
        InkMenuButton(title: title, filters: filters, sections: sections) { isOpen in
            InkMenuBox(height: height, isOpen: isOpen) { Text(value) }
        }
        .buttonStyle(InkBareStyle())
        .frame(width: width)
        .accessibilityValue(value)
    }
}

/// Picks one of several values from a menu.
struct InkPicker<Value: Hashable>: View {
    let title: String
    let value: String
    @Binding var selection: Value
    var width: CGFloat?
    var height: CGFloat = 40
    var filters: [InkMenuFilter] = []
    let options: [InkOption<Value>]

    var body: some View {
        InkMenu(title: title, value: value, width: width, height: height, filters: filters) {
            [.choices(options, selection: $selection)]
        }
    }
}

// MARK: - Right click

extension View {
    /// A menu for a right click, or a click with Control.
    func inkContextMenu(_ title: String, items: @escaping () -> [InkMenuItem]) -> some View {
        overlay { InkRightClick(title: title, items: items).accessibilityHidden(true) }
    }
}

private struct InkRightClick: NSViewRepresentable {
    let title: String
    let items: () -> [InkMenuItem]

    func makeNSView(context: Context) -> Catcher { Catcher() }

    func updateNSView(_ view: Catcher, context: Context) {
        view.open = { [title, items] point, window in
            InkMenuPresenter.shared.open(title, sections: [InkMenuSection(nil, items())], at: CGRect(origin: point, size: .zero), in: window)
        }
    }

    final class Catcher: NSView {
        var open: (CGPoint, NSWindow) -> Void = { _, _ in }

        /// Every other click goes to the view below.
        override func hitTest(_ point: NSPoint) -> NSView? {
            guard let event = NSApp.currentEvent, Self.isRightClick(event) else { return nil }
            return super.hitTest(point)
        }

        override func rightMouseDown(with event: NSEvent) { open(at: event) }
        override func mouseDown(with event: NSEvent) { open(at: event) }

        private func open(at event: NSEvent) {
            guard let window else { return }
            open(window.convertPoint(toScreen: event.locationInWindow), window)
        }

        private static func isRightClick(_ event: NSEvent) -> Bool {
            event.type == .rightMouseDown || event.type == .leftMouseDown && event.modifierFlags.contains(.control)
        }
    }
}
