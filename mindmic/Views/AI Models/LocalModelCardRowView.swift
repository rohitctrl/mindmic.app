import SwiftUI
import AppKit
// MARK: - Local Model Card View
struct LocalModelCardView: View {
    let model: LocalModel
    let isDownloaded: Bool
    let isCurrent: Bool
    let downloadProgress: [String: Double]
    let modelURL: URL?
    let isWarming: Bool
    
    // Actions
    var deleteAction: () -> Void
    var setDefaultAction: () -> Void
    var downloadAction: () -> Void
    private var isDownloading: Bool {
        downloadProgress.keys.contains(model.name + "_main") || 
        downloadProgress.keys.contains(model.name + "_coreml")
    }
    
    var body: some View {
        ModelRow(name: model.displayName, tags: tags, note: model.description) {
            ModelFact(model.language, icon: .globe)
            ModelFact(model.size, icon: .drive)
            ModelScore("Speed", model.speed * 10)
            ModelScore("Accuracy", model.accuracy * 10)
        } extra: {
            if isDownloading {
                DownloadProgressView(
                    modelName: model.name,
                    downloadProgress: downloadProgress
                )
                .padding(.top, 10)
            }
            if isDownloaded && isWarming && !isCurrent {
                HStack(spacing: 10) {
                    Text("Optimizing model for your device...").ink(14, .semibold, line: 20)
                    InkBusyDots()
                }
                .padding(.top, 6)
            }
        } actions: {
            if isCurrent {
                // The tag next to the name says it
            } else if isDownloaded {
                if !isWarming {
                    InkButton("Set as Default", kind: .outlined, size: .medium, action: setDefaultAction)
                }
            } else {
                InkButton(isDownloading ? "Downloading..." : "Download", icon: isDownloading ? nil : .save, size: .medium, action: downloadAction)
                    .disabled(isDownloading)
            }
            
            if isDownloaded {
                LocalModelMenu(model: model.displayName, modelURL: modelURL, deleteAction: deleteAction)
            }
        }
    }
    
    private var tags: [InkTag] {
        if isCurrent { return [InkTag("Default")] }
        return isDownloaded ? [InkTag("Downloaded", .outline)] : []
    }
}

private struct LocalModelMenu: View {
    let model: String
    let modelURL: URL?
    let deleteAction: () -> Void
    
    var body: some View {
        ModelMenu(model: model) {
            [
                InkMenuItem("Delete Model", icon: .trash, action: deleteAction),
                InkMenuItem("Show in Finder", icon: .folder) {
                    if let modelURL = modelURL {
                        NSWorkspace.shared.selectFile(modelURL.path, inFileViewerRootedAtPath: "")
                    }
                },
            ]
        }
    }
}

// MARK: - Imported Local Model (minimal UI)
struct ImportedLocalModelCardView: View {
    let model: ImportedLocalModel
    let isDownloaded: Bool
    let isCurrent: Bool
    let modelURL: URL?

    var deleteAction: () -> Void
    var setDefaultAction: () -> Void

    var body: some View {
        ModelRow(name: model.displayName, tags: tags, note: "Imported local model") {
            ModelFact(model.language, icon: .globe)
        } extra: {
        } actions: {
            if isDownloaded {
                if !isCurrent {
                    InkButton("Set as Default", kind: .outlined, size: .medium, action: setDefaultAction)
                }
                LocalModelMenu(model: model.displayName, modelURL: modelURL, deleteAction: deleteAction)
            }
        }
    }

    private var tags: [InkTag] {
        if isCurrent { return [InkTag("Default")] }
        return isDownloaded ? [InkTag("Imported", .outline)] : []
    }
}
