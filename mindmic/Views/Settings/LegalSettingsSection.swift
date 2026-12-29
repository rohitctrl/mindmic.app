import SwiftUI

/// The license Mindmic comes under, the notices of the work it includes, and its source code.
struct LegalSettingsSection: View {
    @State private var document: LegalDocument?

    var body: some View {
        InkGroup("License & Source Code", note: "What you may do with Mindmic") {
            Text("Mindmic is free software under the GNU General Public License, version 3. You may use, copy, change and share it under that license. It comes with no warranty.")
                .inkNote(15)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                InkButton("License", kind: .outlined, size: .medium) { document = .license }
                InkButton("Third Party Notices", kind: .outlined, size: .medium) { document = .thirdParty }
                InkButton("Source Code", kind: .outlined, size: .medium) { NSWorkspace.shared.open(AppLinks.sourceCode) }
            }
            .padding(.top, 14)
            .padding(.bottom, 4)
        }
        .inkSheet(item: $document) { document in
            LegalDocumentView(document: document) { self.document = nil }
        }
    }
}

/// A legal text that ships inside the app. The files are at the top of the repository.
enum LegalDocument: String, Identifiable, CaseIterable {
    case license, thirdParty

    var id: String { rawValue }

    var title: String {
        switch self {
        case .license: "License"
        case .thirdParty: "Third Party Notices"
        }
    }

    private var files: [String] {
        switch self {
        case .license: ["NOTICE", "LICENSE"]
        case .thirdParty: ["THIRD_PARTY_NOTICES.txt"]
        }
    }

    /// The text in paragraphs, so that only the visible ones have to be drawn.
    func paragraphs(in bundle: Bundle = .main) -> [String] {
        files
            .compactMap { bundle.url(forResource: $0, withExtension: nil) }
            .compactMap { try? String(contentsOf: $0, encoding: .utf8) }
            .flatMap { $0.components(separatedBy: "\n\n") }
            .map { $0.trimmingCharacters(in: .newlines) }
            .filter { !$0.isEmpty }
    }
}

private struct LegalDocumentView: View {
    let document: LegalDocument
    let onClose: () -> Void
    @State private var paragraphs: [String] = []

    var body: some View {
        InkSheet(document.title, width: 680, height: 560) {
            Button(action: onClose) {
                InkSymbol(.cross, size: 22, weight: 2.6).padding(8)
            }
            .buttonStyle(InkBareStyle())
            .accessibilityLabel("Close")
            .help("Close")
            .padding(.trailing, -8)
        } content: {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
                        Text(verbatim: paragraph)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(Ink.ink)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(24)
            }
        }
        .onAppear { paragraphs = document.paragraphs() }
    }
}
