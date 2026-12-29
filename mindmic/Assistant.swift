import AppKit
import Carbon
import SwiftData
import SwiftUI

/// One conversation with the assistant.
@MainActor
final class AssistantModel: ObservableObject {
    struct Turn: Identifiable, Equatable {
        enum Reply: Equatable {
            case waiting
            case answer(String)
            case failure(String)
        }

        let id = UUID()
        let question: String
        /// The entry in History, for a question that was spoken.
        var entry: UUID?
        var reply = Reply.waiting

        var answer: String? { if case .answer(let text) = reply { text } else { nil } }
    }

    @Published private(set) var turns: [Turn] = []
    @Published var draft = ""
    /// What was selected in the app in front when the conversation began.
    @Published var selection: String?
    /// Says why nothing can be asked yet.
    @Published var problem: String?

    private let answer: ([AssistantClient.Message]) async throws -> String
    private let onAnswer: (Turn) -> Void
    /// How much of the conversation the model can take, in characters.
    var room: () -> Int = { 60_000 }
    private var request: Task<Void, Never>?

    init(answer: @escaping ([AssistantClient.Message]) async throws -> String, onAnswer: @escaping (Turn) -> Void = { _ in }) {
        self.answer = answer
        self.onAnswer = onAnswer
    }

    var isWaiting: Bool { turns.last?.reply == .waiting }

    func sendDraft() {
        guard !isWaiting else { return }
        let question = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else { return }
        draft = ""
        ask(question)
    }

    func ask(_ question: String, entry: UUID? = nil) {
        stop()
        turns.append(Turn(question: question, entry: entry))
        send()
    }

    func retry() {
        guard let last = turns.last, case .failure = last.reply else { return }
        turns[turns.count - 1].reply = .waiting
        send()
    }

    func startOver() {
        request?.cancel()
        request = nil
        turns = []
        selection = nil
        problem = nil
    }

    /// Gives up on an answer that did not come yet.
    func stop() {
        request?.cancel()
        request = nil
        if isWaiting { turns[turns.count - 1].reply = .failure("Stopped.") }
    }

    private func send() {
        guard let turn = turns.last else { return }
        let messages = Self.messages(for: turns, selection: selection, room: room())
        request = Task { [weak self, answer] in
            let reply: Turn.Reply
            do {
                reply = .answer(try await answer(messages))
            } catch {
                reply = .failure(Self.explanation(of: error))
            }
            // The user may have stopped it, or asked something else.
            guard !Task.isCancelled, let self, let index = self.turns.firstIndex(where: { $0.id == turn.id }) else { return }
            self.turns[index].reply = reply
            if case .answer = reply { self.onAnswer(self.turns[index]) }
        }
    }

    private static func explanation(of error: Error) -> String {
        guard let error = error as? URLError else { return error.localizedDescription }
        return switch error.code {
        case .cannotConnectToHost: "The AI provider could not be reached. If you use Ollama, check that it is running."
        case .timedOut: "The answer took too long."
        default: EnhancementError.networkError.localizedDescription
        }
    }

    /// The newest questions and answers that fit. Questions without an answer are left out, apart from the last one.
    static func messages(for turns: [Turn], selection: String?, room: Int) -> [AssistantClient.Message] {
        guard let last = turns.last else { return [] }
        var left = room - last.question.count - (selection?.count ?? 0)
        var kept: [AssistantClient.Message] = []
        for turn in turns.dropLast().reversed() {
            guard let answer = turn.answer else { continue }
            left -= turn.question.count + answer.count
            guard left >= 0 else { break }
            kept = [.init(role: .user, text: turn.question), .init(role: .assistant, text: answer)] + kept
        }
        kept.append(.init(role: .user, text: last.question))
        if let selection, !selection.isEmpty {
            kept[0] = .init(role: .user, text: "<SELECTED_TEXT>\n\(selection)\n</SELECTED_TEXT>\n\n\(kept[0].text)")
        }
        return kept
    }
}

struct AssistantView: View {
    static let size = CGSize(width: 560, height: 500)

    @ObservedObject var model: AssistantModel
    var isListening = false
    var isBusy = false
    var isTrialOver = false
    var speak: () -> Void = {}
    var paste: (String) -> Void = { _ in }
    var openEnhancement: () -> Void = {}
    var close: () -> Void = {}

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text("Assistant").inkSubheading()
                Spacer(minLength: 0)
                if !model.turns.isEmpty {
                    InkButton("New conversation", icon: .plus, kind: .outlined, size: .small, action: model.startOver)
                }
                InkButton(icon: .cross, name: "Close", size: .small, action: close)
            }
            .padding(12)
            InkRule(2)
            if let selection = model.selection { about(selection) }
            conversation
            if isTrialOver {
                InkRule.row
                Text("Your trial has ended. You can still type a question. Buy a license to ask by voice.")
                    .inkCaption()
                    .padding(.vertical, 8)
            }
            InkRule(2)
            HStack(spacing: 8) {
                InkField(model.turns.isEmpty ? "Ask anything" : "Ask a follow up question", text: $model.draft, startsFocused: true, onSubmit: model.sendDraft)
                InkButton(icon: isListening ? .tick : .mic, name: isListening ? "Finish the question" : "Ask by voice", kind: isListening ? .filled : .outlined, height: 40, action: speak)
                    .disabled(isBusy)
                InkButton("Ask", size: .medium, height: 40, action: model.sendDraft)
                    .disabled(model.isWaiting || model.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(12)
            .disabled(model.problem != nil)
        }
        .foregroundStyle(Ink.ink)
        .padding(2)
        .frame(width: Self.size.width, height: Self.size.height)
        .background(Ink.paper)
        .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Assistant")
    }

    private func about(_ selection: String) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text("Selected text").inkCaption()
                Text(selection.replacingOccurrences(of: "\n", with: " "))
                    .inkNote()
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                InkButton(icon: .cross, name: "Leave out the selected text", size: .small) { model.selection = nil }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            InkRule.row
        }
    }

    @ViewBuilder
    private var conversation: some View {
        if let problem = model.problem, model.turns.isEmpty {
            VStack(spacing: 14) {
                Text(problem).inkBody().multilineTextAlignment(.center)
                InkButton("Open Enhancement", size: .medium, action: openEnhancement)
            }
            .padding(30)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if model.turns.isEmpty {
            Text(isListening ? "Listening" : isBusy ? "Writing down your question" : "Type a question, or press the microphone and speak.")
                .inkNote()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollViewReader { reader in
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(model.turns) { turn in
                            row(turn, isLast: turn.id == model.turns.last?.id).id(turn.id)
                        }
                    }
                }
                .inkScroll()
                .onChange(of: model.turns) {
                    // A long answer is read from its start.
                    if let last = model.turns.last { reader.scrollTo(last.id, anchor: .top) }
                }
            }
        }
    }

    private func row(_ turn: AssistantModel.Turn, isLast: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(turn.question)
                .ink(15, .semibold, line: 21)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .foregroundStyle(Ink.onPink)
                .inkOnPink()
                .background(Ink.pink)
            VStack(alignment: .leading, spacing: 10) {
                switch turn.reply {
                case .waiting:
                    HStack {
                        Text("Thinking").inkNote()
                        Spacer(minLength: 0)
                        InkButton("Stop", kind: .outlined, size: .small, action: model.stop)
                    }
                case .answer(let text):
                    Text(text)
                        .inkBody()
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 8) {
                        InkButton("Paste", icon: .clipboard, kind: .outlined, size: .small) { paste(text) }
                        InkButton("Copy", icon: .copy, kind: .outlined, size: .small) {
                            let copied = ClipboardManager.copyToClipboard(text)
                            NotificationManager.shared.showNotification(title: copied ? "Copied" : "Failed to copy", type: copied ? .success : .error)
                        }
                    }
                case .failure(let reason):
                    Text(reason).inkBody().fixedSize(horizontal: false, vertical: true)
                    if isLast { InkButton("Try again", icon: .redo, kind: .outlined, size: .small, action: model.retry) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
        }
    }
}

/// Follows the recorder, so the window shows when it is listening.
private struct AssistantWindowContent: View {
    let model: AssistantModel
    @ObservedObject var whisperState: WhisperState
    let assistant: Assistant

    var body: some View {
        AssistantView(
            model: model,
            isListening: whisperState.recordingState == .recording && whisperState.isAskingAssistant,
            isBusy: whisperState.recordingState != .idle && !(whisperState.recordingState == .recording && whisperState.isAskingAssistant),
            isTrialOver: whisperState.licenseViewModel.licenseState == .trialExpired,
            speak: { assistant.speak(whisperState) },
            paste: assistant.paste,
            openEnhancement: {
                assistant.close()
                assistant.openEnhancement()
            },
            close: assistant.close
        )
    }
}

/// Takes the typing without bringing Mindmic to the front, so an answer can go to the app the user is in.
private final class AssistantPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

@MainActor
final class Assistant {
    static let shared = Assistant()

    /// Set when the app starts.
    var openEnhancement: () -> Void = {}
    private(set) var panel: NSPanel?
    private var model: AssistantModel?
    private var monitor: Any?

    /// For the shortcut: starts a spoken question, or finishes it.
    func speak(_ whisperState: WhisperState) {
        if whisperState.recordingState == .recording {
            // A dictation goes on as a dictation.
            guard whisperState.isAskingAssistant else { return }
            Task { await whisperState.toggleMiniRecorder() }
            return
        }
        guard whisperState.recordingState == .idle, !whisperState.isMiniRecorderVisible else { return }
        let model = conversation(whisperState)
        guard model.problem == nil else { return show(whisperState) }
        Task { await whisperState.toggleMiniRecorder(forAssistant: true) }
    }

    /// For the menu: opens the window to type in.
    func open(_ whisperState: WhisperState) {
        _ = conversation(whisperState)
        show(whisperState)
    }

    func ask(_ question: String, entry: UUID, _ whisperState: WhisperState) {
        let model = conversation(whisperState)
        show(whisperState)
        guard model.problem == nil, !question.isEmpty else { return }
        model.ask(question, entry: entry)
    }

    /// A question that was cancelled or not understood leaves nothing behind.
    func forgetUnlessOpen() {
        if panel == nil { model = nil }
    }

    func close() {
        model?.startOver()
        model = nil
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        panel?.orderOut(nil)
        panel = nil
    }

    fileprivate func paste(_ text: String) {
        guard let panel else { return }
        // The app in front gets the keyboard back, and the answer stays in view.
        panel.orderOut(nil)
        panel.orderFrontRegardless()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            CursorPaster.pasteAtCursor(text)
        }
    }

    // MARK: - The conversation

    private func conversation(_ whisperState: WhisperState) -> AssistantModel {
        let service = whisperState.enhancementService
        if let model {
            model.problem = Self.problem(service)
            return model
        }
        let context = whisperState.modelContext
        let model = AssistantModel(answer: { messages in
            guard let service, service.isConfigured, let ai = service.getAIService() else { throw EnhancementError.notConfigured }
            let provider = ai.selectedProvider
            let model = provider == .ollama ? provider.defaultModel : ai.currentModel
            return try await AssistantClient(provider: provider, model: model, key: ai.apiKey).answer(to: messages)
        }, onAnswer: { turn in
            Self.save(turn, model: service?.getAIService()?.currentModel, in: context)
        })
        // The model on this Mac has room for about three thousand words, the answer included.
        let isSmall = { service?.getAIService()?.selectedProvider == .onDevice }
        model.room = { isSmall() ? 7_000 : 60_000 }
        model.problem = Self.problem(service)
        if model.problem == nil {
            model.selection = Self.selectedText().map { String($0.prefix(isSmall() ? 4_000 : 20_000)) }
        }
        self.model = model
        return model
    }

    private static func problem(_ service: AIEnhancementService?) -> String? {
        guard let service, service.isConfigured, let provider = service.getAIService()?.selectedProvider,
              provider != .elevenLabs, provider != .deepgram else {
            return "The assistant uses the AI provider from the Enhancement page. Set one up there first."
        }
        return nil
    }

    private static func selectedText() -> String? {
        guard AXIsProcessTrusted(), let app = NSWorkspace.shared.frontmostApplication, app != .current else { return nil }
        let text: String?
        if let field = FocusedField.current() {
            text = field.selectedText
        } else {
            // Some apps only show what is selected when it is copied. Password fields have the system's own protection.
            text = IsSecureEventInputEnabled() ? nil : SelectedTextService.fetchSelectedText()
        }
        let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    /// The entry may be gone by now, for example when History is set to delete everything at once.
    static func save(_ turn: AssistantModel.Turn, model: String?, in context: ModelContext) {
        guard let id = turn.entry, let answer = turn.answer else { return }
        guard let entry = try? context.fetch(FetchDescriptor<Transcription>(predicate: #Predicate { $0.id == id })).first else { return }
        entry.enhancedText = answer
        entry.promptName = "Assistant"
        entry.aiEnhancementModelName = model
        try? context.save()
    }

    // MARK: - The window

    private func show(_ whisperState: WhisperState) {
        guard let model else { return }
        if let panel { return panel.makeKeyAndOrderFront(nil) }
        let size = AssistantView.size
        let screen = NSScreen.main?.visibleFrame ?? .zero
        let frame = CGRect(x: screen.midX - size.width / 2, y: screen.minY + (screen.height - size.height) * 0.62, width: size.width, height: size.height)
        let panel = AssistantPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hasShadow = true
        panel.animationBehavior = .none
        panel.isMovableByWindowBackground = true
        panel.title = "Assistant"
        let host = NSHostingView(rootView: AssistantWindowContent(model: model, whisperState: whisperState, assistant: self))
        host.sizingOptions = []
        panel.contentView = host
        self.panel = panel
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self, weak panel] event in
            MainActor.assumeIsolated {
                guard let self, let panel, event.window === panel, event.keyCode == 53 else { return event }
                if (panel.firstResponder as? NSTextView)?.hasMarkedText() == true { return event }
                self.close()
                return nil
            }
        }
        panel.makeKeyAndOrderFront(nil)
    }
}
