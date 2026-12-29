import SwiftUI

// Sheets and alerts are drawn inside the window, over a veil that covers all of it. The view that wants one attaches
// `inkSheet` or `inkAlert`, and `inkDialogs()` at the root of the window shows it.
// Inside a sheet, close it with the binding. `@Environment(\.dismiss)` would close the whole window.

/// One open sheet or alert.
private struct InkDialog: Identifiable {
    let id: UUID
    let content: AnyView
    let cancel: () -> Void
}

private struct InkDialogKey: PreferenceKey {
    static let defaultValue: [InkDialog] = []

    static func reduce(value: inout [InkDialog], nextValue: () -> [InkDialog]) { value += nextValue() }
}

private struct InkDialogCountKey: PreferenceKey {
    static let defaultValue = 0

    static func reduce(value: inout Int, nextValue: () -> Int) { value += nextValue() }
}

extension View {
    /// Shows the sheets and alerts that views inside ask for.
    func inkDialogs() -> some View { modifier(InkDialogHost()) }

    func inkSheet<Sheet: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> Sheet) -> some View {
        modifier(InkDialogPresenter(isPresented: isPresented, sheet: content))
    }

    func inkSheet<Item, Sheet: View>(item: Binding<Item?>, @ViewBuilder content: @escaping (Item) -> Sheet) -> some View {
        let isPresented = Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } })
        return inkSheet(isPresented: isPresented) {
            if let item = item.wrappedValue { content(item) }
        }
    }

    /// Asks or tells something. Every button closes the alert first and then does its work.
    func inkAlert(_ title: String, message: String? = nil, isPresented: Binding<Bool>, actions: [InkAlertAction] = [.ok]) -> some View {
        inkSheet(isPresented: isPresented) {
            InkAlert(title: title, message: message, actions: actions) { isPresented.wrappedValue = false }
        }
    }
}

/// Lets code outside the views tell something in the main window. Several notices show one after the other.
@MainActor
final class InkNotices: ObservableObject {
    struct Notice {
        let title: String
        let message: String
        let actions: [InkAlertAction]
    }

    static let shared = InkNotices()
    @Published fileprivate(set) var waiting: [Notice] = []

    func show(_ title: String, message: String, actions: [InkAlertAction] = [.ok]) {
        waiting.append(Notice(title: title, message: message, actions: actions))
    }
}

private struct InkNoticePresenter: ViewModifier {
    @ObservedObject private var notices = InkNotices.shared

    func body(content: Content) -> some View {
        let close = { if !notices.waiting.isEmpty { notices.waiting.removeFirst() } }
        content.inkSheet(isPresented: Binding(get: { !notices.waiting.isEmpty }, set: { if !$0 { close() } })) {
            if let notice = notices.waiting.first {
                InkAlert(title: notice.title, message: notice.message, actions: notice.actions, close: close)
            }
        }
    }
}

extension View {
    /// Shows what `InkNotices` has to tell. Goes inside `inkDialogs()`.
    func inkNotices() -> some View { modifier(InkNoticePresenter()) }
}

private struct InkDialogPresenter<Sheet: View>: ViewModifier {
    @Binding var isPresented: Bool
    let sheet: () -> Sheet
    @State private var id = UUID()

    func body(content: Content) -> some View {
        content
            .transformPreference(InkDialogKey.self) { dialogs in
                guard isPresented else { return }
                dialogs.append(InkDialog(id: id, content: AnyView(sheet()), cancel: { isPresented = false }))
            }
            .transformPreference(InkDialogCountKey.self) { count in
                if isPresented { count += 1 }
            }
    }
}

private struct InkDialogHost: ViewModifier {
    @State private var isCovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .disabled(isCovered)
            .environment(\.isCovered, isCovered)
            .accessibilityHidden(isCovered)
            .overlayPreferenceValue(InkDialogKey.self) { dialogs in
                ZStack {
                    ForEach(dialogs) { dialog in
                        InkDialogLayer(dialog: dialog)
                            .disabled(dialog.id != dialogs.last?.id)
                            .transition(.opacity)
                    }
                }
                .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: dialogs.map(\.id))
            }
            .onPreferenceChange(InkDialogCountKey.self) { [$isCovered] count in
                $isCovered.wrappedValue = count > 0
            }
            .transformPreference(InkDialogKey.self) { $0 = [] }
            .transformPreference(InkDialogCountKey.self) { $0 = 0 }
    }
}

private struct InkDialogLayer: View {
    let dialog: InkDialog

    var body: some View {
        ZStack {
            Ink.veil
                .contentShape(Rectangle())
                .onTapGesture {}
                .accessibilityHidden(true)
            // Escape closes the sheet, whatever has the focus.
            Button("Cancel", action: dialog.cancel)
                .keyboardShortcut(.cancelAction)
                .opacity(0)
                .accessibilityHidden(true)
            dialog.content
                .foregroundStyle(Ink.ink)
                .padding(20)
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(.isModal)
        }
        .onAppear { AccessibilityNotification.ScreenChanged().post() }
        // A sheet can open another one on top of itself.
        .inkDialogs()
    }
}

/// The frame of a sheet: its title and buttons at the top, the content below.
struct InkSheet<Actions: View, Content: View>: View {
    let title: String
    let titleSize: CGFloat
    let width: CGFloat
    var height: CGFloat?
    @ViewBuilder let actions: Actions
    @ViewBuilder let content: Content

    init(_ title: String, titleSize: CGFloat = 30, width: CGFloat, height: CGFloat? = nil, @ViewBuilder actions: () -> Actions, @ViewBuilder content: () -> Content) {
        self.title = title
        self.titleSize = titleSize
        self.width = width
        self.height = height
        self.actions = actions()
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Text(title)
                    .ink(titleSize, .heavy, tracking: -0.045, line: 34)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 16)
                actions
            }
            .padding(.horizontal, 24)
            .frame(height: 65)
            InkRule(3)
            content
        }
        .padding(3)
        .frame(width: width)
        .frame(maxHeight: height)
        .background(Ink.paper)
        .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 3) }
        // Without a container of its own, the title would replace the names of the buttons.
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

struct InkAlertAction {
    enum Kind { case main, cancel, destructive }

    let title: String
    let kind: Kind
    let icon: InkIcon?
    let action: () -> Void

    init(_ title: String, _ kind: Kind = .main, icon: InkIcon? = nil, action: @escaping () -> Void = {}) {
        self.title = title
        self.kind = kind
        self.icon = icon
        self.action = action
    }

    static let ok = InkAlertAction("OK")
    static let cancel = InkAlertAction("Cancel", .cancel)
}

private struct InkAlert: View {
    let title: String
    let message: String?
    let actions: [InkAlertAction]
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .ink(28, .heavy, tracking: -0.045, line: 30)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let message {
                Text(message)
                    .ink(16, line: 23)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .padding(.top, 10)
            }
            HStack(spacing: 10) {
                Spacer(minLength: 0)
                ForEach(Array(actions.enumerated()), id: \.offset) { _, action in
                    InkButton(action.title, icon: action.icon, kind: action.kind == .cancel ? .outlined : .filled) {
                        close()
                        action.action()
                    }
                    // Return never deletes anything.
                    .keyboardShortcut(action.kind == .main ? .defaultAction : nil)
                }
            }
            .padding(.top, 20)
        }
        .padding(.horizontal, 24)
        .padding(.top, 24)
        .padding(.bottom, 22)
        .padding(3)
        .frame(width: 440)
        .background(Ink.paper)
        .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 3) }
        // Without a container of its own, the title would replace the names of the buttons.
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

// MARK: - Controls under a sheet

private struct IsCoveredKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// A sheet lies over this part of the window.
    fileprivate(set) var isCovered: Bool {
        get { self[IsCoveredKey.self] }
        set { self[IsCoveredKey.self] = newValue }
    }
}

/// Whether a control should look enabled. While a sheet covers it, the control keeps its look: the veil already dims it.
@propertyWrapper
struct InkEnabled: DynamicProperty {
    private final class Memory { var wasEnabled = true }

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.isCovered) private var isCovered
    @State private var memory = Memory()

    var wrappedValue: Bool { isCovered ? memory.wasEnabled : isEnabled }

    func update() {
        if !isCovered { memory.wasEnabled = isEnabled }
    }
}
