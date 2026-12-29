import SwiftUI
import AppKit

// MARK: - Custom Model Card View
struct CustomModelCardView: View {
    let model: CustomCloudModel
    let isCurrent: Bool
    var setDefaultAction: () -> Void
    var deleteAction: () -> Void
    var editAction: (CustomCloudModel) -> Void
    
    var body: some View {
        ModelRow(name: model.displayName, tags: [isCurrent ? InkTag("Default") : InkTag("Custom", .outline)], note: model.description) {
            ModelFact("Custom Provider", icon: .cloud)
            ModelFact(model.language, icon: .globe)
            ModelFact("OpenAI Compatible", icon: .seal)
        } extra: {
        } actions: {
            if !isCurrent {
                InkButton("Set as Default", kind: .outlined, size: .medium, action: setDefaultAction)
            }
            
            ModelMenu(model: model.displayName) {
                [
                    InkMenuItem("Edit Model", icon: .pencil) { editAction(model) },
                    InkMenuItem("Delete Model", icon: .trash) { deleteAction() },
                ]
            }
        }
    }
}
