import AppKit
import SwiftData
import SwiftUI

/// The entries that Quick History shows, and which of them is highlighted.
@MainActor
final class QuickHistoryModel: ObservableObject {
    static let limit = 50

    @Published var search = "" { didSet { if search != oldValue { load() } } }
    @Published private(set) var entries: [Transcription] = []
    @Published var highlighted = 0
    /// Changes when the list should scroll to the highlighted row.
    @Published private(set) var scrolls = 0
    private let context: ModelContext
    private var pointer = NSEvent.mouseLocation

    init(context: ModelContext) {
        self.context = context
        load()
    }

    /// The text that was pasted at the time.
    static func text(of entry: Transcription) -> String {
        let enhanced = entry.enhancedText ?? ""
        // When the enhancement fails, its place holds the error, and the original words were pasted.
        let isUsable = !enhanced.isEmpty && !enhanced.hasPrefix("Enhancement failed: ")
        return (!isUsable ? entry.text : enhanced).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var chosen: Transcription? { entries.indices.contains(highlighted) ? entries[highlighted] : nil }

    func move(_ steps: Int) {
        pointer = NSEvent.mouseLocation
        highlighted = max(0, min(entries.count - 1, highlighted + steps))
        scrolls += 1
    }

    /// Rows that scroll under a resting pointer do not take the highlight.
    func hover(_ index: Int) {
        guard NSEvent.mouseLocation != pointer else { return }
        pointer = NSEvent.mouseLocation
        highlighted = index
    }

    private func load() {
        var descriptor = FetchDescriptor<Transcription>(sortBy: [SortDescriptor(\.timestamp, order: .reverse)])
        let search = search.trimmingCharacters(in: .whitespacesAndNewlines)
        if !search.isEmpty {
            descriptor.predicate = #Predicate { entry in
                entry.text.localizedStandardContains(search) || (entry.enhancedText?.localizedStandardContains(search) ?? false)
            }
        }
        // A few more, for the ones that are left out.
        descriptor.fetchLimit = Self.limit * 2
        let unusable = [TranscriptionStatus.failed.rawValue, TranscriptionStatus.pending.rawValue]
        entries = Array(((try? context.fetch(descriptor)) ?? []).filter { entry in
            !unusable.contains(entry.transcriptionStatus ?? "") || !(entry.enhancedText ?? "").isEmpty || entry.isFromFile
        }.filter { !Self.text(of: $0).isEmpty }.prefix(Self.limit))
        highlighted = 0
        scrolls += 1
    }
}

private extension Transcription {
    /// Transcribed files are finished when they are saved, but their status is never set.
    var isFromFile: Bool {
        transcriptionStatus == TranscriptionStatus.pending.rawValue && audioFileURL?.contains("/transcribed_") == true
    }
}

struct QuickHistoryView: View {
    static let size = CGSize(width: 600, height: 452)

    @ObservedObject var model: QuickHistoryModel
    let choose: (Transcription) -> Void

    var body: some View {
        VStack(spacing: 0) {
            InkField("Search your history", text: $model.search, icon: .search, startsFocused: true)
                .padding(12)
            InkRule(2)
            if model.entries.isEmpty {
                Text(model.search.isEmpty ? "Your transcripts will show up here" : "Nothing found")
                    .inkNote()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                list
            }
            InkRule(2)
            HStack(spacing: 18) {
                Text("Return pastes")
                Text("Command C copies")
                Spacer(minLength: 0)
                Text("Escape closes")
            }
            .inkCaption()
            .padding(.horizontal, 14)
            .frame(height: 38)
        }
        .foregroundStyle(Ink.ink)
        .padding(2)
        .frame(width: Self.size.width, height: Self.size.height)
        .background(Ink.paper)
        .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Quick History")
    }

    private var list: some View {
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(model.entries.enumerated()), id: \.element.id) { index, entry in
                        if index > 0 { InkRule.row }
                        row(entry, isHighlighted: index == model.highlighted)
                            .onHover { if $0 { model.hover(index) } }
                            .id(entry.id)
                    }
                }
            }
            .inkScroll()
            .onChange(of: model.scrolls) { if let id = model.chosen?.id { reader.scrollTo(id) } }
        }
    }

    private func row(_ entry: Transcription, isHighlighted: Bool) -> some View {
        Button { choose(entry) } label: {
            HStack(alignment: .top, spacing: 14) {
                Text(QuickHistoryModel.text(of: entry).replacingOccurrences(of: "\n", with: " "))
                    .ink(15, .semibold, line: 21)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(entry.timestamp, format: Calendar.current.isDateInToday(entry.timestamp) ? .dateTime.hour().minute() : .dateTime.day().month())
                    .ink(14, .semibold, line: 21)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .foregroundStyle(isHighlighted ? Ink.onPink : Ink.ink)
            .inkOnPink(isHighlighted)
            .background(isHighlighted ? Ink.pink : .clear)
        }
        .buttonStyle(InkBareStyle())
        .accessibilityAddTraits(isHighlighted ? .isSelected : [])
    }
}

/// Takes the typing without bringing Mindmic to the front, so a paste goes to the app the user is in.
private final class QuickHistoryPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

/// Opens Quick History over any app.
@MainActor
final class QuickHistory {
    static let shared = QuickHistory()

    private(set) var panel: NSPanel?
    private var monitor: Any?
    private var observer: NSObjectProtocol?
    /// Replaced in tests.
    var paste: (String) -> Void = { text in
        let addsSpace = UserDefaults.standard.object(forKey: "AppendTrailingSpace") as? Bool ?? true
        // The keys of the shortcut are up again, and the app in front has the keyboard back.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            CursorPaster.pasteAtCursor(addsSpace ? text + " " : text)
        }
    }

    func toggle(context: ModelContext) {
        if panel == nil { open(context: context) } else { close() }
    }

    private func open(context: ModelContext) {
        let model = QuickHistoryModel(context: context)
        let size = QuickHistoryView.size
        let screen = NSScreen.main?.visibleFrame ?? .zero
        let frame = CGRect(x: screen.midX - size.width / 2, y: screen.minY + (screen.height - size.height) * 0.62, width: size.width, height: size.height)
        let panel = QuickHistoryPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hasShadow = true
        panel.animationBehavior = .none
        panel.title = "Quick History"
        let host = NSHostingView(rootView: QuickHistoryView(model: model) { [weak self] in self?.choose($0) })
        host.sizingOptions = []
        panel.contentView = host
        self.panel = panel

        observer = NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: panel, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self, weak panel] event in
            MainActor.assumeIsolated {
                guard let self, let panel, event.window === panel else { return event }
                return self.handle(event, panel: panel, model: model) ? nil : event
            }
        }
        panel.makeKeyAndOrderFront(nil)
    }

    func close() {
        guard let panel else { return }
        self.panel = nil
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        panel.orderOut(nil)
    }

    private func choose(_ entry: Transcription) {
        let text = QuickHistoryModel.text(of: entry)
        close()
        paste(text)
    }

    /// Whether the window used the key.
    func handle(_ event: NSEvent, panel: NSPanel, model: QuickHistoryModel) -> Bool {
        let editor = panel.firstResponder as? NSTextView
        // Letters that are still being put together belong to the search field.
        if editor?.hasMarkedText() == true { return false }
        let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
        if modifiers == .command, event.charactersIgnoringModifiers == "c", (editor?.selectedRange().length ?? 0) == 0 {
            guard let entry = model.chosen else { return true }
            let copied = ClipboardManager.copyToClipboard(QuickHistoryModel.text(of: entry))
            close()
            NotificationManager.shared.showNotification(title: copied ? "Copied" : "Failed to copy transcription", type: copied ? .success : .error)
            return true
        }
        guard modifiers.isEmpty else { return false }
        switch event.keyCode {
        case 125: model.move(1)
        case 126: model.move(-1)
        case 121: model.move(5)
        case 116: model.move(-5)
        case 36, 76: if let entry = model.chosen { choose(entry) }
        case 53: close()
        default: return false
        }
        return true
    }
}
