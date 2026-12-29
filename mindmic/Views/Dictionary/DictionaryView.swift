import SwiftUI

struct DictionaryItem: Identifiable, Hashable, Codable {
    let id: UUID
    var word: String
    var dateAdded: Date
    
    init(id: UUID = UUID(), word: String, dateAdded: Date = Date()) {
        self.id = id
        self.word = word
        self.dateAdded = dateAdded
    }
    
    // Legacy support for decoding old data with isEnabled property
    private enum CodingKeys: String, CodingKey {
        case id, word, dateAdded, isEnabled
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        word = try container.decode(String.self, forKey: .word)
        dateAdded = try container.decode(Date.self, forKey: .dateAdded)
        // Ignore isEnabled during decoding - all items are enabled by default now
        _ = try? container.decodeIfPresent(Bool.self, forKey: .isEnabled)
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(word, forKey: .word)
        try container.encode(dateAdded, forKey: .dateAdded)
        // Don't encode isEnabled anymore
    }
}

class DictionaryManager: ObservableObject {
    @Published var items: [DictionaryItem] = []
    private let saveKey = "CustomDictionaryItems"
    private let whisperPrompt: WhisperPrompt
    
    init(whisperPrompt: WhisperPrompt) {
        self.whisperPrompt = whisperPrompt
        loadItems()
    }
    
    func loadItems() {
        guard let data = UserDefaults.standard.data(forKey: saveKey) else { return }
        
        if let savedItems = try? JSONDecoder().decode([DictionaryItem].self, from: data) {
            items = savedItems.sorted(by: { $0.dateAdded > $1.dateAdded })
        }
    }
    
    private func saveItems() {
        if let encoded = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(encoded, forKey: saveKey)
        }
    }
    
    func addWord(_ word: String) {
        let normalizedWord = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !items.contains(where: { $0.word.lowercased() == normalizedWord.lowercased() }) else {
            return
        }
        
        let newItem = DictionaryItem(word: normalizedWord)
        items.insert(newItem, at: 0)
        saveItems()
    }
    
    func removeWord(_ word: String) {
        items.removeAll(where: { $0.word == word })
        saveItems()
    }
    
    var allWords: [String] {
        items.map { $0.word }
    }
}

struct DictionaryView: View {
    @StateObject private var dictionaryManager: DictionaryManager
    @ObservedObject var whisperPrompt: WhisperPrompt
    @ObservedObject private var offlineWords = OfflineWordsModel.shared
    @AppStorage(CorrectionWatcher.settingKey) private var learnsFromCorrections = true
    @State private var newWord = ""
    @State private var showAlert = false
    @State private var alertMessage = ""
    
    init(whisperPrompt: WhisperPrompt) {
        self.whisperPrompt = whisperPrompt
        _dictionaryManager = StateObject(wrappedValue: DictionaryManager(whisperPrompt: whisperPrompt))
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Information Section
            Text("Add names and terms Mindmic should spell your way. AI enhancement uses them, and Parakeet can too, without the internet.")
                .inkBody()
                .fixedSize(horizontal: false, vertical: true)
            
            // Input Section
            HStack(spacing: 8) {
                InkField("Add word to dictionary", text: $newWord, onSubmit: addWords)
                InkButton(icon: .plus, name: "Add word", kind: .filled, height: 40, action: addWords)
                    .disabled(newWord.isEmpty)
            }
            .padding(.top, 12)
            
            InkRow("Offline with Parakeet", note: offlineNote) { offlineControl }
                .padding(.top, 20)
            InkRule.row
            InkRow("Learn from corrections", note: "Fix a word right after Mindmic pastes it, and Mindmic offers to remember it. It looks at that text field for up to a minute, only on this Mac, and never at passwords.", isOn: $learnsFromCorrections)
            InkRule.row
            
            // Words List
            if !dictionaryManager.items.isEmpty {
                Text("Dictionary Items (\(dictionaryManager.items.count))")
                    .inkSubheading()
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 24)
                
                InkFlow(spacing: 10) {
                    ForEach(dictionaryManager.items) { item in
                        DictionaryItemView(item: item) {
                            dictionaryManager.removeWord(item.word)
                        }
                    }
                }
                .padding(.top, 14)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .dictionaryDidChange)) { _ in dictionaryManager.loadItems() }
        .inkAlert("Dictionary", message: alertMessage, isPresented: $showAlert)
    }
    
    private var offlineNote: String {
        switch offlineWords.state {
        case .missing: "Needs one more model, a 100 MB download. It listens for your words on this Mac."
        case .downloading: "Downloading. You can keep using Mindmic."
        case .installed: "On. Your words are corrected on this Mac, even without AI enhancement."
        case .failed: "The download did not finish. Check your connection and try again."
        }
    }
    
    @ViewBuilder
    private var offlineControl: some View {
        switch offlineWords.state {
        case .missing, .failed:
            InkButton(offlineWords.state == .failed ? "Try again" : "Download", kind: .outlined, size: .small) {
                Task { await offlineWords.download() }
            }
        case .downloading(let part):
            InkProgressBar(value: part)
                .frame(width: 140)
                .accessibilityLabel("Download")
        case .installed:
            InkButton("Remove", kind: .outlined, size: .small) {
                Task { await offlineWords.remove() }
            }
        }
    }
    
    private func addWords() {
        let input = newWord.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else { return }
        
        let parts = input
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        
        guard !parts.isEmpty else { return }
        
        if parts.count == 1, let word = parts.first {
            if dictionaryManager.items.contains(where: { $0.word.lowercased() == word.lowercased() }) {
                alertMessage = "'\(word)' is already in the dictionary"
                showAlert = true
                return
            }
            dictionaryManager.addWord(word)
            newWord = ""
            return
        }
        
        for word in parts {
            let lower = word.lowercased()
            if !dictionaryManager.items.contains(where: { $0.word.lowercased() == lower }) {
                dictionaryManager.addWord(word)
            }
        }
        newWord = ""
    }
}

struct DictionaryItemView: View {
    let item: DictionaryItem
    let onDelete: () -> Void
    
    var body: some View {
        HStack(spacing: 4) {
            Text(item.word)
                .inkLabel()
                .lineLimit(1)
            
            Button(action: onDelete) {
                InkSymbol(.cross, size: 14, weight: 2.4)
                    .padding(6)
            }
            .buttonStyle(InkBareStyle())
            .accessibilityLabel("Remove \(item.word)")
            .help("Remove word")
        }
        .padding(.leading, 14)
        .padding(.trailing, 4)
        .frame(height: 40)
        .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
    }
}
