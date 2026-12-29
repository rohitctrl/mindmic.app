import Foundation
import SwiftData
import Testing
@testable import mindmic

@Suite("Assistant", .serialized)
@MainActor
struct AssistantTests {
    typealias Message = AssistantClient.Message

    private func finish(_ model: AssistantModel) async {
        for _ in 0..<200 where model.isWaiting { try? await Task.sleep(for: .milliseconds(10)) }
    }

    @Test func aFollowUpQuestionBringsTheConversationAlong() async {
        var sent: [[Message]] = []
        let model = AssistantModel(answer: { sent.append($0); return "Answer \(sent.count)" })
        model.selection = "some text"
        model.ask("First?")
        await finish(model)
        model.draft = "  And second? "
        model.sendDraft()
        await finish(model)
        #expect(model.draft.isEmpty)
        #expect(model.turns.map(\.answer) == ["Answer 1", "Answer 2"])
        #expect(sent.last?.map(\.role) == [.user, .assistant, .user])
        #expect(sent.last?.first?.text == "<SELECTED_TEXT>\nsome text\n</SELECTED_TEXT>\n\nFirst?")
        #expect(sent.last?.last?.text == "And second?")
    }

    @Test func aFailedQuestionCanBeAskedAgain() async {
        var tries = 0
        let model = AssistantModel(answer: { _ in
            tries += 1
            if tries == 1 { throw URLError(.notConnectedToInternet) }
            return "Here"
        })
        model.ask("Hello?")
        await finish(model)
        #expect(model.turns.last?.reply == .failure("Network connection failed. Check your internet."))
        model.retry()
        await finish(model)
        #expect(model.turns.map(\.answer) == ["Here"])
    }

    @Test func aLateAnswerDoesNotComeBackAfterStop() async {
        var saved = 0
        let model = AssistantModel(answer: { _ in try? await Task.sleep(for: .milliseconds(40)); return "Late" }, onAnswer: { _ in saved += 1 })
        model.ask("One?")
        model.stop()
        #expect(model.turns.last?.reply == .failure("Stopped."))
        model.ask("Two?")
        model.startOver()
        try? await Task.sleep(for: .milliseconds(120))
        #expect(model.turns.isEmpty)
        #expect(saved == 0)
    }

    @Test func oldQuestionsMakeRoomForNewOnes() {
        func turn(_ question: String, _ reply: AssistantModel.Turn.Reply) -> AssistantModel.Turn {
            var turn = AssistantModel.Turn(question: question)
            turn.reply = reply
            return turn
        }
        let turns = [turn("aaaaa", .answer("bbbbb")), turn("lost", .failure("no")), turn("ccccc", .answer("ddddd")), turn("eeeee", .waiting)]
        #expect(AssistantModel.messages(for: turns, selection: nil, room: 100).map(\.text) == ["aaaaa", "bbbbb", "ccccc", "ddddd", "eeeee"])
        #expect(AssistantModel.messages(for: turns, selection: nil, room: 16).map(\.text) == ["ccccc", "ddddd", "eeeee"])
        #expect(AssistantModel.messages(for: turns, selection: nil, room: 1).map(\.text) == ["eeeee"])
    }

    private func sent(by provider: AIProvider) throws -> (request: URLRequest, body: [String: Any]) {
        let request = try AssistantClient(provider: provider, model: "m", key: "test-key").request(for: [
            Message(role: .user, text: "a"), Message(role: .assistant, text: "b"), Message(role: .user, text: "c"),
        ])
        let data = try #require(request.httpBody)
        return (request, try #require(JSONSerialization.jsonObject(with: data) as? [String: Any]))
    }

    @Test func everyProviderGetsItsOwnFormat() throws {
        let anthropic = try sent(by: .anthropic)
        #expect(anthropic.request.value(forHTTPHeaderField: "x-api-key") == "test-key")
        #expect(anthropic.body["system"] as? String == AssistantClient.instructions)
        #expect((anthropic.body["messages"] as? [[String: String]])?.map { $0["role"] } == ["user", "assistant", "user"])

        let router = try sent(by: .openRouter)
        #expect(router.request.value(forHTTPHeaderField: "Authorization") == "Bearer test-key")
        #expect((router.body["messages"] as? [[String: String]])?.map { $0["role"] } == ["system", "user", "assistant", "user"])

        let ollama = try sent(by: .ollama)
        #expect(ollama.request.url?.path == "/api/chat")
        #expect(ollama.request.value(forHTTPHeaderField: "Authorization") == nil)
    }

    @Test func readsAnswersAndErrors() throws {
        func read(_ json: String, _ status: Int = 200) throws -> String { try AssistantClient.answer(in: Data(json.utf8), status: status) }
        #expect(try read(#"{"content":[{"type":"text","text":"A"}]}"#) == "A")
        #expect(try read(#"{"choices":[{"message":{"content":"B"}}]}"#) == "B")
        #expect(try read(#"{"message":{"role":"assistant","content":"C"}}"#) == "C")
        #expect(throws: EnhancementError.self) { try read("{}") }
        do {
            _ = try read(#"{"error":{"message":"No such model"}}"#, 404)
            Issue.record("An error has to be thrown")
        } catch {
            #expect(error.localizedDescription == "No such model")
        }
    }

    @Test func aSpokenQuestionKeepsItsAnswerInHistory() throws {
        let container = try ModelContainer(for: Transcription.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let entry = Transcription(text: "Question?", duration: 1, transcriptionStatus: .completed)
        container.mainContext.insert(entry)
        try container.mainContext.save()
        var turn = AssistantModel.Turn(question: "Question?", entry: entry.id)
        turn.reply = .answer("Yes.")
        Assistant.save(turn, model: "m", in: container.mainContext)
        #expect(entry.enhancedText == "Yes.")
        #expect(entry.promptName == "Assistant")
        container.mainContext.delete(entry)
        try container.mainContext.save()
        // Must not bring it back, or crash.
        Assistant.save(turn, model: "m", in: container.mainContext)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<Transcription>()) == 0)
    }
}
