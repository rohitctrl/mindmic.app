import SwiftUI
import Combine
import AppKit

struct ParakeetModelCardRowView: View {
    let model: ParakeetModel
    @ObservedObject var whisperState: WhisperState

    var isCurrent: Bool {
        whisperState.currentTranscriptionModel?.name == model.name
    }

    var isDownloaded: Bool {
        whisperState.isParakeetModelDownloaded(model)
    }

    var isDownloading: Bool {
        whisperState.isParakeetModelDownloading(model)
    }

    var body: some View {
        ModelRow(name: model.displayName, tags: tags, note: model.description) {
            ModelFact(model.language, icon: .globe)
            ModelFact(model.size, icon: .drive)
            ModelScore("Speed", model.speed * 10)
            ModelScore("Accuracy", model.accuracy * 10)
        } extra: {
            if isDownloading {
                InkProgressBar(value: whisperState.downloadProgress[model.name] ?? 0.0)
                    .animation(.smooth, value: whisperState.downloadProgress[model.name])
                    .accessibilityLabel("Downloading \(model.displayName)")
                    .padding(.top, 10)
            }
        } actions: {
            if isCurrent {
                // The tag next to the name says it
            } else if isDownloaded {
                InkButton("Set as Default", kind: .outlined, size: .medium) {
                    Task {
                        await whisperState.setDefaultTranscriptionModel(model)
                    }
                }
            } else {
                InkButton(isDownloading ? "Downloading..." : "Download", icon: isDownloading ? nil : .save, size: .medium) {
                    Task {
                        await whisperState.downloadParakeetModel(model)
                    }
                }
                .disabled(isDownloading)
            }
            
            if isDownloaded {
                ModelMenu(model: model.displayName) {
                    [
                        InkMenuItem("Delete Model", icon: .trash) { whisperState.deleteParakeetModel(model) },
                        InkMenuItem("Show in Finder", icon: .folder) { whisperState.showParakeetModelInFinder(model) },
                    ]
                }
            }
        }
    }

    private var tags: [InkTag] {
        let experimental = model.isExperimental ? [InkTag("Experimental", .outline)] : []
        if isCurrent { return experimental + [InkTag("Default")] }
        return isDownloaded ? experimental + [InkTag("Downloaded", .outline)] : experimental
    }
}
