import SwiftUI
import AppKit

struct ModelCardRowView: View {
    let model: any TranscriptionModel
    @ObservedObject var whisperState: WhisperState
    let isDownloaded: Bool
    let isCurrent: Bool
    let downloadProgress: [String: Double]
    let modelURL: URL?
    let isWarming: Bool
    
    // Actions
    var deleteAction: () -> Void
    var setDefaultAction: () -> Void
    var downloadAction: () -> Void
    var editAction: ((CustomCloudModel) -> Void)?
    var body: some View {
        Group {
            switch model.provider {
            case .local:
                if let localModel = model as? LocalModel {
                    LocalModelCardView(
                        model: localModel,
                        isDownloaded: isDownloaded,
                        isCurrent: isCurrent,
                        downloadProgress: downloadProgress,
                        modelURL: modelURL,
                        isWarming: isWarming,
                        deleteAction: deleteAction,
                        setDefaultAction: setDefaultAction,
                        downloadAction: downloadAction
                    )
                } else if let importedModel = model as? ImportedLocalModel {
                    ImportedLocalModelCardView(
                        model: importedModel,
                        isDownloaded: isDownloaded,
                        isCurrent: isCurrent,
                        modelURL: modelURL,
                        deleteAction: deleteAction,
                        setDefaultAction: setDefaultAction
                    )
                }
            case .parakeet:
                if let parakeetModel = model as? ParakeetModel {
                    ParakeetModelCardRowView(
                        model: parakeetModel,
                        whisperState: whisperState
                    )
                }
            case .nativeApple:
                if let nativeAppleModel = model as? NativeAppleModel {
                    NativeAppleModelCardView(
                        model: nativeAppleModel,
                        isCurrent: isCurrent,
                        setDefaultAction: setDefaultAction
                    )
                }
            case .groq, .elevenLabs, .deepgram, .mistral, .gemini:
                if let cloudModel = model as? CloudModel {
                    CloudModelCardView(
                        model: cloudModel,
                        isCurrent: isCurrent,
                        setDefaultAction: setDefaultAction
                    )
                }
            case .custom:
                if let customModel = model as? CustomCloudModel {
                    CustomModelCardView(
                        model: customModel,
                        isCurrent: isCurrent,
                        setDefaultAction: setDefaultAction,
                        deleteAction: deleteAction,
                        editAction: editAction ?? { _ in }
                    )
                }
            }
        }
    }
}

// MARK: - Shared parts

/// One model in the list: its name and tags, its facts in one line, a description, and its buttons on the right.
struct ModelRow<Facts: View, Extra: View, Actions: View>: View {
    let name: String
    let tags: [InkTag]
    let note: String
    @ViewBuilder let facts: Facts
    @ViewBuilder let extra: Extra
    @ViewBuilder let actions: Actions

    var body: some View {
        VStack(spacing: 0) {
            InkRule.row
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 9) {
                        Text(name)
                            .ink(20, .heavy, tracking: -0.035, line: 24)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .accessibilityAddTraits(.isHeader)
                        ForEach(Array(tags.enumerated()), id: \.offset) { _, tag in tag }
                    }
                    HStack(spacing: 13) { facts }
                        .padding(.top, 6)
                    Text(note)
                        .inkNote()
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 5)
                    extra
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 8) { actions }
            }
            .padding(.top, 14)
            .padding(.bottom, 15)
        }
    }
}

struct ModelFact: View {
    let text: String
    let icon: InkIcon

    init(_ text: String, icon: InkIcon) {
        self.text = text
        self.icon = icon
    }

    var body: some View {
        HStack(spacing: 6) {
            InkSymbol(icon, size: 16)
            Text(text).ink(14, line: 18).lineLimit(1).fixedSize()
        }
        .inkSoft()
    }
}

/// A score out of ten, for example the speed of a model.
struct ModelScore: View {
    let label: String
    let score: Double

    init(_ label: String, _ score: Double) {
        self.label = label
        self.score = score
    }

    var body: some View {
        HStack(spacing: 6) {
            Text(label).ink(14, line: 18).inkSoft()
            InkRating(score: score)
            Text(String(format: "%.1f", score)).ink(14, .bold, line: 18)
        }
        .lineLimit(1)
        .fixedSize()
        .accessibilityElement(children: .combine)
    }
}

/// The square button with three dots.
struct ModelMenu: View {
    let model: String
    let items: () -> [InkMenuItem]

    var body: some View {
        InkMenuButton(title: "More for \(model)") { [InkMenuSection(nil, items())] } label: { _ in InkSymbol(.more, size: 16) }
            .buttonStyle(InkButtonStyle(kind: .outlined, size: .medium, square: true))
            .fixedSize()
    }
}
