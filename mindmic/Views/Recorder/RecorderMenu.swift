import AppKit
import SwiftUI

/// Finds the place for a menu of the recorder: below it if there is room, otherwise above.
/// Everything is in screen coordinates, counted from the lower left corner.
enum RecorderMenuPlace {
    private static let gap: CGFloat = 6
    private static let margin: CGFloat = 8

    static func origin(of menu: CGSize, button: CGRect, recorder: CGRect, screen: CGRect) -> CGPoint {
        let below = recorder.minY - gap - menu.height
        let y = below >= screen.minY ? below : recorder.maxY + gap
        let x = button.midX - menu.width / 2
        return CGPoint(
            x: max(screen.minX + margin, min(x, screen.maxX - margin - menu.width)),
            y: max(screen.minY, min(y, screen.maxY - menu.height))
        )
    }
}

extension View {
    /// Opens a menu next to this button. It gets a small window of its own, because the recorder is too small to hold it.
    func recorderMenu<Menu: View>(_ name: String, isPresented: Bool, @ViewBuilder content: () -> Menu) -> some View {
        background(RecorderMenuAnchor(name: name, menu: isPresented ? AnyView(content()) : nil))
    }
}

private struct RecorderMenuAnchor: NSViewRepresentable {
    let name: String
    let menu: AnyView?

    func makeNSView(context: Context) -> Anchor { Anchor() }

    func updateNSView(_ anchor: Anchor, context: Context) { anchor.show(menu, name: name) }

    static func dismantleNSView(_ anchor: Anchor, coordinator: ()) { anchor.close() }

    final class Anchor: NSView {
        private var panel: Panel?

        /// Clicks belong to the button in front.
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        func show(_ menu: AnyView?, name: String) {
            guard let menu, let recorder = window, let screen = recorder.screen ?? NSScreen.main else { return close() }
            let panel = panel ?? open(name, over: recorder)
            panel.host.rootView = menu
            let size = panel.host.fittingSize
            let button = recorder.convertToScreen(convert(bounds, to: nil))
            let origin = RecorderMenuPlace.origin(of: size, button: button, recorder: recorder.frame, screen: screen.visibleFrame)
            panel.setFrame(CGRect(origin: origin, size: size), display: true)
        }

        func close() {
            guard let panel else { return }
            self.panel = nil
            panel.parent?.removeChildWindow(panel)
            panel.orderOut(nil)
        }

        /// The menu moves with the recorder and goes away with it.
        private func open(_ name: String, over recorder: NSWindow) -> Panel {
            let panel = Panel(name)
            panel.level = recorder.level
            panel.collectionBehavior = recorder.collectionBehavior
            recorder.addChildWindow(panel, ordered: .above)
            self.panel = panel
            return panel
        }

        override func viewWillMove(toWindow newWindow: NSWindow?) {
            super.viewWillMove(toWindow: newWindow)
            if newWindow == nil { close() }
        }
    }

    /// Never takes the keyboard away from the app the user is writing in.
    final class Panel: NSPanel {
        let host = NSHostingView(rootView: AnyView(EmptyView()))

        init(_ name: String) {
            super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            isFloatingPanel = true
            hidesOnDeactivate = false
            isReleasedWhenClosed = false
            backgroundColor = .clear
            isOpaque = false
            hasShadow = true
            contentView = host
            setAccessibilityLabel(name)
        }

        override var canBecomeKey: Bool { false }
        override var canBecomeMain: Bool { false }
    }
}

// MARK: - What is in a menu

/// A menu of the recorder: a heading over a pink line, then the rows. Many rows scroll.
struct RecorderMenu<Heading: View, Rows: View>: View {
    let width: CGFloat
    let rowsHeight: CGFloat
    @ViewBuilder let heading: Heading
    @ViewBuilder let rows: Rows

    var body: some View {
        VStack(spacing: 0) {
            heading
                .font(InkFont.font(12, .heavy))
                .tracking(-0.03 * 12)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 35)
            Rectangle().fill(RecorderInk.pink).frame(height: 1.5)
            ScrollView {
                VStack(spacing: 0) { rows }
            }
            .inkScroll()
            .frame(height: min(rowsHeight, 290))
            .padding(.vertical, 5)
        }
        .foregroundStyle(RecorderInk.text)
        .frame(width: width)
        .background(RecorderInk.ground)
        .environment(\.colorScheme, .dark)
    }
}

extension RecorderMenu {
    init(width: CGFloat, rowCount: Int, @ViewBuilder heading: () -> Heading, @ViewBuilder rows: () -> Rows) {
        self.init(width: width, rowsHeight: CGFloat(rowCount) * recorderMenuRowHeight, heading: heading, rows: rows)
    }
}

private let recorderMenuRowHeight: CGFloat = 28

/// One choice in a menu of the recorder. The chosen one is pink and has a tick.
struct RecorderMenuRow<Icon: View>: View {
    let title: String
    let isSelected: Bool
    /// The choice is remembered but not in use, because the whole menu is switched off.
    var isOff = false
    let action: () -> Void
    @ViewBuilder let icon: Icon
    @State private var isHovered = false

    var body: some View {
        let isPink = isSelected && !isOff
        Button(action: action) {
            HStack(spacing: 8) {
                icon.frame(width: 16)
                Text(title)
                    .font(InkFont.font(12, isPink ? .heavy : .semibold))
                    .tracking(-0.02 * 12)
                    .lineLimit(1)
                Spacer(minLength: 4)
                if isSelected { InkSymbol(.tick, size: 12, weight: 2.8) }
            }
            .padding(.horizontal, 12)
            .frame(height: recorderMenuRowHeight)
            .foregroundStyle(isPink ? RecorderInk.ground : RecorderInk.text.opacity(isOff ? 0.6 : 1))
            .background(isPink ? RecorderInk.pink : isHovered ? RecorderInk.text.opacity(0.14) : .clear)
        }
        .buttonStyle(InkBareStyle())
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A small switch at the right end of a menu's heading. The whole heading can be clicked.
struct RecorderSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        let isOn = configuration.isOn
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 8) {
                configuration.label
                Spacer(minLength: 4)
                Rectangle()
                    .fill(isOn ? RecorderInk.ground : .clear)
                    .strokeBorder(isOn ? RecorderInk.ground : RecorderInk.text, lineWidth: 1.5)
                    .frame(width: 10, height: 10)
                    .padding(3)
                    .frame(width: 28, height: 16, alignment: isOn ? .trailing : .leading)
                    .background(isOn ? RecorderInk.hot : .clear)
                    .overlay { Rectangle().strokeBorder(RecorderInk.text, lineWidth: 1.5) }
            }
        }
        .buttonStyle(InkBareStyle())
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.switch)
        }
    }
}

/// The recorder, its menus and the notices look the same in light and dark mode, because they lie on top of other apps.
enum RecorderInk {
    static let ground = Ink.Shades.ink.fixed
    static let text = Ink.Shades.onInk.fixed
    static let pink = Ink.Shades.pink.fixed
    static let hot = Ink.Shades.hot.fixed
    /// Dots that wait for their turn.
    static let dim = Color(red: 0x4d / 255, green: 0x74 / 255, blue: 0x63 / 255)
}
