import SwiftUI

extension String: Identifiable {
    public var id: String { self }
}

enum SortMode: String {
    case originalAsc = "originalAsc"
    case originalDesc = "originalDesc"
    case replacementAsc = "replacementAsc"
    case replacementDesc = "replacementDesc"
}

enum SortColumn {
    case original
    case replacement
}

class WordReplacementManager: ObservableObject {
    @Published var replacements: [String: String] {
        didSet {
            UserDefaults.standard.set(replacements, forKey: "wordReplacements")
        }
    }
    
    @Published var isEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isEnabled, forKey: "IsWordReplacementEnabled")
        }
    }
    
    init() {
        self.replacements = UserDefaults.standard.dictionary(forKey: "wordReplacements") as? [String: String] ?? [:]
        self.isEnabled = UserDefaults.standard.bool(forKey: "IsWordReplacementEnabled")
    }
    
    /// Words can also be added while the page is open.
    func reload() {
        replacements = UserDefaults.standard.dictionary(forKey: "wordReplacements") as? [String: String] ?? [:]
        isEnabled = UserDefaults.standard.bool(forKey: "IsWordReplacementEnabled")
    }
    
    func addReplacement(original: String, replacement: String) {
        // Preserve comma-separated originals as a single entry
        let trimmed = original.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        replacements[trimmed] = replacement
    }
    
    func removeReplacement(original: String) {
        replacements.removeValue(forKey: original)
    }
    
    func updateReplacement(oldOriginal: String, newOriginal: String, newReplacement: String) {
        // Replace old key with the new comma-preserved key
        replacements.removeValue(forKey: oldOriginal)
        let trimmed = newOriginal.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        replacements[trimmed] = newReplacement
    }
}

struct WordReplacementView: View {
    @StateObject private var manager = WordReplacementManager()
    @State private var showAddReplacementModal = false
    @State private var showAlert = false
    @State private var editingOriginal: String? = nil
    
    @State private var alertMessage = ""
    @State private var sortMode: SortMode = .originalAsc
    
    init() {
        if let savedSort = UserDefaults.standard.string(forKey: "wordReplacementSortMode"),
           let mode = SortMode(rawValue: savedSort) {
            _sortMode = State(initialValue: mode)
        }
    }
    
    private var sortedReplacements: [(key: String, value: String)] {
        let pairs = Array(manager.replacements)
        
        switch sortMode {
        case .originalAsc:
            return pairs.sorted { $0.key.localizedCaseInsensitiveCompare($1.key) == .orderedAscending }
        case .originalDesc:
            return pairs.sorted { $0.key.localizedCaseInsensitiveCompare($1.key) == .orderedDescending }
        case .replacementAsc:
            return pairs.sorted { $0.value.localizedCaseInsensitiveCompare($1.value) == .orderedAscending }
        case .replacementDesc:
            return pairs.sorted { $0.value.localizedCaseInsensitiveCompare($1.value) == .orderedDescending }
        }
    }
    
    private func toggleSort(for column: SortColumn) {
        switch column {
        case .original:
            sortMode = (sortMode == .originalAsc) ? .originalDesc : .originalAsc
        case .replacement:
            sortMode = (sortMode == .replacementAsc) ? .replacementDesc : .replacementAsc
        }
        UserDefaults.standard.set(sortMode.rawValue, forKey: "wordReplacementSortMode")
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Info Section with Toggle
            HStack(spacing: 24) {
                Text("Define word replacements to automatically replace specific words or phrases")
                    .inkBody()
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 480, alignment: .leading)
                
                Spacer(minLength: 0)
                
                HStack(spacing: 10) {
                    Text("Enable").inkLabel().accessibilityHidden(true)
                    Toggle("Enable", isOn: $manager.isEnabled)
                        .toggleStyle(.ink)
                }
                .help("Enable automatic word replacement after transcription")
            }
            
            if manager.replacements.isEmpty {
                EmptyStateView(showAddModal: $showAddReplacementModal)
            } else {
                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        sortButton("Original", column: .original, isActive: sortMode == .originalAsc || sortMode == .originalDesc, isAscending: sortMode == .originalAsc)
                            .frame(width: ReplacementRow.originalWidth, alignment: .leading)
                        InkSymbol(.right, size: 16)
                            .frame(width: ReplacementRow.arrowWidth, alignment: .leading)
                        sortButton("Replacement", column: .replacement, isActive: sortMode == .replacementAsc || sortMode == .replacementDesc, isAscending: sortMode == .replacementAsc)
                        Spacer(minLength: 12)
                        InkButton(icon: .plus, name: "Add Replacement", kind: .filled, size: .small) {
                            showAddReplacementModal = true
                        }
                    }
                    .frame(height: 42)
                    InkRule(2)
                    
                    LazyVStack(spacing: 0) {
                        ForEach(Array(sortedReplacements.enumerated()), id: \.offset) { index, pair in
                            ReplacementRow(
                                original: pair.key,
                                replacement: pair.value,
                                onDelete: { manager.removeReplacement(original: pair.key) },
                                onEdit: { editingOriginal = pair.key }
                            )
                            InkRule.row
                        }
                    }
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .dictionaryDidChange)) { _ in manager.reload() }
        .inkSheet(isPresented: $showAddReplacementModal) {
            AddReplacementSheet(manager: manager) { showAddReplacementModal = false }
        }
        // Edit existing replacement
        .inkSheet(item: $editingOriginal) { original in
            EditReplacementSheet(manager: manager, originalKey: original) { editingOriginal = nil }
        }
    }
    
    private func sortButton(_ title: String, column: SortColumn, isActive: Bool, isAscending: Bool) -> some View {
        Button { toggleSort(for: column) } label: {
            HStack(spacing: 6) {
                Text(title).ink(15, .bold, line: 21)
                if isActive { InkSymbol(isAscending ? .up : .down, size: 14, weight: 2.4) }
            }
            .frame(height: 42)
        }
        .buttonStyle(InkBareStyle())
        .accessibilityLabel("Sort by \(title.lowercased())")
        .accessibilityValue(isActive ? (isAscending ? "ascending" : "descending") : "")
    }
}

struct EmptyStateView: View {
    @Binding var showAddModal: Bool
    
    var body: some View {
        InkEmpty(
            "No", "Replacements",
            message: "Add word replacements to automatically replace text.",
            size: 44,
            height: 270,
            glow: .glow(fromRight: 104, fromBottom: 56, reach: 250, spacing: 12)
        ) {
            InkButton("Add Replacement", icon: .plus) {
                showAddModal = true
            }
        }
    }
}

struct AddReplacementSheet: View {
    @ObservedObject var manager: WordReplacementManager
    let onClose: () -> Void
    @State private var originalWord = ""
    @State private var replacementWord = ""
    
    var body: some View {
        InkSheet("Add Word Replacement", titleSize: 26, width: 580) {
            InkButton("Cancel", kind: .outlined, size: .medium, action: onClose)
            InkButton("Add", size: .medium, action: addReplacement)
                .disabled(originalWord.isEmpty || replacementWord.isEmpty)
                .keyboardShortcut(.defaultAction)
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                // Description
                Text("Define a word or phrase to be automatically replaced.")
                    .inkBody()
                    .padding(.bottom, 18)
                
                ReplacementFields(
                    originalWord: $originalWord,
                    replacementWord: $replacementWord,
                    hint: "Separate multiple originals with commas, e.g. Mind mic, Mindmike, Mine mic"
                )
                
                // Example Section
                Text("Examples")
                    .inkSubheading()
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 22)
                    .padding(.bottom, 6)
                // Single original -> replacement
                example("my website link", "https://www.mindmic.xyz")
                // Comma-separated originals -> single replacement
                example("Mind mic, Mindmike, Mine mic", "Mindmic")
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 14)
        }
    }
    
    private func example(_ original: String, _ replacement: String) -> some View {
        VStack(spacing: 0) {
            InkRule.row
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Original:").ink(13, .semibold, line: 18).inkSoft()
                    Text(original).inkBody()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                InkSymbol(.right, size: 18)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Replacement:").ink(13, .semibold, line: 18).inkSoft()
                    Text(replacement).ink(15, .bold, line: 21)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 11)
        }
        .accessibilityElement(children: .combine)
    }
    
    private func addReplacement() {
        let original = originalWord
        let replacement = replacementWord
        
        // Validate that at least one non-empty token exists
        let tokens = original
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !tokens.isEmpty && !replacement.isEmpty else { return }
        
        manager.addReplacement(original: original, replacement: replacement)
        onClose()
    }
}

/// The two fields that adding and editing have in common.
struct ReplacementFields: View {
    @Binding var originalWord: String
    @Binding var replacementWord: String
    var hint: String?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Original Text Section
            label("Original Text")
            InkField("Enter word or phrase to replace (use commas for multiple)", text: $originalWord)
            if let hint {
                Text(hint).inkNote().padding(.top, 6)
            }
            
            // Replacement Text Section
            label("Replacement Text")
                .padding(.top, 18)
            InkEditor(name: "Replacement Text", text: $replacementWord, size: 15)
                .frame(height: 104)
        }
    }
    
    private func label(_ title: String) -> some View {
        HStack {
            Text(title).ink(14, .semibold, line: 18)
            Spacer()
            Text("Required").ink(13, .semibold, line: 18).inkSoft()
        }
        .padding(.bottom, 6)
        .accessibilityElement(children: .combine)
    }
}

struct ReplacementRow: View {
    static let originalWidth: CGFloat = 270
    static let arrowWidth: CGFloat = 44
    let original: String
    let replacement: String
    let onDelete: () -> Void
    let onEdit: () -> Void
    
    var body: some View {
        HStack(spacing: 0) {
            // Original Text Container
            Text(original)
                .ink(16, line: 21)
                .inkSoft()
                .lineLimit(2)
                .padding(.trailing, 12)
                .frame(width: Self.originalWidth, alignment: .leading)
            
            // Arrow
            InkSymbol(.right, size: 16)
                .frame(width: Self.arrowWidth, alignment: .leading)
            
            // Replacement Text Container
            Text(replacement)
                .ink(16, .bold, tracking: -0.01, line: 21)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            HStack(spacing: 6) {
                InkButton(icon: .pencil, name: "Edit replacement", size: .small, action: onEdit)
                InkButton(icon: .cross, name: "Remove replacement", size: .small, action: onDelete)
            }
            .padding(.leading, 12)
        }
        .padding(.vertical, 5)
        .frame(minHeight: 53)
    }
}
