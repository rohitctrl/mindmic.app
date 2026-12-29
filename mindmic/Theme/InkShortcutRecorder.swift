import KeyboardShortcuts
import SwiftUI

/// Records a keyboard shortcut and shows it as key caps.
/// The recorder that comes with KeyboardShortcuts does the work: it lies invisibly on top, so all of its checks still happen.
struct InkShortcutRecorder: View {
    let title: String
    let name: KeyboardShortcuts.Name
    var onChange: ((KeyboardShortcuts.Shortcut?) -> Void)?
    @State private var shortcut: String
    @State private var isRecording = false
    @State private var isHovered = false

    init(_ title: String, name: KeyboardShortcuts.Name, onChange: ((KeyboardShortcuts.Shortcut?) -> Void)? = nil) {
        self.title = title
        self.name = name
        self.onChange = onChange
        _shortcut = State(initialValue: Self.text(for: name))
    }

    var body: some View {
        HStack(spacing: 8) {
            Group {
                if isRecording || shortcut.isEmpty {
                    Text(isRecording ? "Press Shortcut" : "Record Shortcut")
                        .ink(14, .semibold)
                        .padding(.horizontal, 12)
                        .frame(height: 34)
                        .foregroundStyle(isRecording || isHovered ? Ink.onPink : Ink.soft)
                        .background(isRecording || isHovered ? Ink.pink : .clear)
                        .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
                        .fixedSize()
                } else {
                    InkKeys(keys: InkKeys.caps(in: shortcut))
                        .background(isHovered ? Ink.pink : .clear)
                }
            }
            .accessibilityHidden(true)
            .overlay {
                InvisibleRecorder(title: title, name: name, onChange: onChange) { isActive in
                    if isRecording != isActive { isRecording = isActive }
                }
            }
            .onHover { isHovered = $0 }

            if !shortcut.isEmpty {
                Button {
                    KeyboardShortcuts.setShortcut(nil, for: name)
                    onChange?(nil)
                } label: {
                    InkSymbol(.cross, size: 14, weight: 2.4).padding(4)
                }
                .buttonStyle(InkBareStyle())
                .padding(-4)
                .accessibilityLabel("Remove the shortcut for \(title)")
                .help("Remove")
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .init("KeyboardShortcuts_shortcutByNameDidChange"))) { notification in
            if notification.userInfo?["name"] as? KeyboardShortcuts.Name == name { shortcut = Self.text(for: name) }
        }
        .onChange(of: name) { shortcut = Self.text(for: name) }
    }

    private static func text(for name: KeyboardShortcuts.Name) -> String {
        KeyboardShortcuts.getShortcut(for: name).map { "\($0)" } ?? ""
    }
}

/// The recorder that comes with KeyboardShortcuts, invisible, to lie over anything that should record a shortcut when clicked.
struct InvisibleRecorder: NSViewRepresentable {
    let title: String
    let name: KeyboardShortcuts.Name
    let onChange: ((KeyboardShortcuts.Shortcut?) -> Void)?
    let onRecording: (Bool) -> Void

    func makeNSView(context: Context) -> Holder { Holder(name: name, onChange: onChange) }

    func updateNSView(_ holder: Holder, context: Context) {
        holder.recorder.shortcutName = name
        holder.recorder.setAccessibilityLabel(title)
        holder.onRecording = onRecording
    }

    /// Holds the real recorder. A click anywhere starts recording, because the recorder's own clear button can't be seen here.
    final class Holder: NSView {
        let recorder: KeyboardShortcuts.RecorderCocoa
        var onRecording: (Bool) -> Void = { _ in }
        private var observer: NSObjectProtocol?

        init(name: KeyboardShortcuts.Name, onChange: ((KeyboardShortcuts.Shortcut?) -> Void)?) {
            recorder = KeyboardShortcuts.RecorderCocoa(for: name, onChange: onChange)
            super.init(frame: .zero)
            recorder.alphaValue = 0
            recorder.focusRingType = .none
            addSubview(recorder)
            observer = NotificationCenter.default.addObserver(forName: .init("KeyboardShortcuts_recorderActiveStatusDidChange"), object: nil, queue: nil) { [weak self] notification in
                guard let self else { return }
                let isActive = notification.userInfo?["isActive"] as? Bool ?? false
                onRecording(isActive && recorder.currentEditor() != nil)
            }
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        deinit {
            if let observer { NotificationCenter.default.removeObserver(observer) }
        }

        override func layout() {
            super.layout()
            recorder.frame = bounds
        }

        override func hitTest(_ point: NSPoint) -> NSView? {
            super.hitTest(point) == nil ? nil : self
        }

        override func mouseDown(with event: NSEvent) {
            if recorder.currentEditor() == nil { window?.makeFirstResponder(recorder) }
        }
    }
}
