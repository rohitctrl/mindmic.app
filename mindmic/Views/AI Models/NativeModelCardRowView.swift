import SwiftUI
import AppKit

// MARK: - Native Apple Model Card View
struct NativeAppleModelCardView: View {
    let model: NativeAppleModel
    let isCurrent: Bool
    var setDefaultAction: () -> Void
    
    var body: some View {
        ModelRow(name: model.displayName, tags: [isCurrent ? InkTag("Default") : InkTag("Built-in", .outline)], note: model.description) {
            ModelFact("Native Apple", icon: .mac)
            ModelFact(model.language, icon: .globe)
            ModelFact("On-Device", icon: .shield)
            ModelFact("macOS 26+", icon: .screen)
        } extra: {
        } actions: {
            if !isCurrent {
                InkButton("Set as Default", kind: .outlined, size: .medium, action: setDefaultAction)
            }
        }
    }
}
