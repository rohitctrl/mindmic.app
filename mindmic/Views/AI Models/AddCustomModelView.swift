import SwiftUI

struct AddCustomModelCardView: View {
    @ObservedObject var customModelManager: CustomModelManager
    var editingModel: CustomCloudModel? = nil
    /// The form was closed without saving.
    var onCancel: () -> Void
    var onModelAdded: () -> Void
    
    @State private var isExpanded = false
    @State private var displayName = ""
    @State private var apiEndpoint = ""
    @State private var apiKey = ""
    @State private var modelName = ""
    @State private var isMultilingual = true
    
    @State private var validationErrors: [String] = []
    @State private var showingAlert = false
    @State private var isSaving = false
    
    var body: some View {
        Group {
            if isExpanded {
                form
            } else {
                // Simple Add Model Button
                Button {
                    withAnimation(.easeOut(duration: 0.2)) {
                        isExpanded = true
                        // Pre-fill values - either from editing model or defaults
                        if let editing = editingModel {
                            displayName = editing.displayName
                            apiEndpoint = editing.apiEndpoint
                            apiKey = editing.apiKey
                            modelName = editing.modelName
                            isMultilingual = editing.isMultilingualModel
                        } else {
                            // Pre-fill some default values when adding new
                            if apiEndpoint.isEmpty {
                                apiEndpoint = "https://api.example.com/v1/audio/transcriptions"
                            }
                            if modelName.isEmpty {
                                modelName = "large-v3-turbo"
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 12) {
                        InkSymbol(editingModel != nil ? .pencil : .plus)
                        Text(editingModel != nil ? "Edit Model" : "Add Model")
                    }
                }
                .buttonStyle(InkButtonStyle(kind: .outlined, height: 64, fillsWidth: true))
            }
        }
        .inkAlert("Validation Errors", message: validationErrors.joined(separator: "\n"), isPresented: $showingAlert)
        .onChange(of: editingModel) { oldValue, newValue in
            if newValue != nil {
                withAnimation(.easeOut(duration: 0.2)) {
                    isExpanded = true
                    // Pre-fill values from editing model
                    if let editing = newValue {
                        displayName = editing.displayName
                        apiEndpoint = editing.apiEndpoint
                        apiKey = editing.apiKey
                        modelName = editing.modelName
                        isMultilingual = editing.isMultilingualModel
                    }
                }
            }
        }
    }
    
    private var form: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(editingModel != nil ? "Edit Custom Model" : "Add Custom Model")
                    .inkHeading()
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button(action: cancel) {
                    InkSymbol(.cross).padding(6)
                }
                .buttonStyle(InkBareStyle())
                .accessibilityLabel("Close")
                .help("Close")
                .padding(-6)
            }
            
            // Disclaimer
            HStack(spacing: 9) {
                InkSymbol(.info, size: 18)
                Text("Only OpenAI-compatible transcription APIs are supported").ink(14, .semibold, line: 20)
            }
            .padding(.top, 10)
            
            // Form fields
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 16) {
                    FormField(title: "Display Name", text: $displayName, placeholder: "My Custom Model")
                    FormField(title: "Model Name", text: $modelName, placeholder: "whisper-1")
                }
                FormField(title: "API Endpoint", text: $apiEndpoint, placeholder: "https://api.example.com/v1/audio/transcriptions")
                FormField(title: "API Key", text: $apiKey, placeholder: "your-api-key", isSecure: true)
            }
            .padding(.top, 16)
            
            HStack(spacing: 8) {
                Toggle("Multilingual Model", isOn: $isMultilingual)
                    .toggleStyle(.ink)
                Text("Multilingual Model")
                    .inkLabel()
                    .padding(.leading, 4)
                    .accessibilityHidden(true)
                Spacer()
                InkButton("Cancel", kind: .outlined, size: .medium, action: cancel)
                InkButton(editingModel != nil ? "Update Model" : "Add Model", icon: editingModel != nil ? .tick : .plus, size: .medium) {
                    addModel()
                }
                .disabled(!isFormValid || isSaving)
            }
            .padding(.top, 18)
        }
        .padding(.horizontal, 22)
        .padding(.top, 20)
        .padding(.bottom, 22)
        .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
    }
    
    private func cancel() {
        withAnimation(.easeOut(duration: 0.2)) {
            isExpanded = false
            clearForm()
        }
        onCancel()
    }
    
    private var isFormValid: Bool {
        !displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !apiEndpoint.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !modelName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    private func clearForm() {
        displayName = ""
        apiEndpoint = ""
        apiKey = ""
        modelName = ""
        isMultilingual = true
    }
    
    private func addModel() {
        let trimmedDisplayName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedApiEndpoint = apiEndpoint.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedApiKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedModelName = modelName.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Generate a name from display name (lowercase, no spaces)
        let generatedName = trimmedDisplayName.lowercased().replacingOccurrences(of: " ", with: "-")
        
        validationErrors = customModelManager.validateModel(
            name: generatedName,
            displayName: trimmedDisplayName,
            apiEndpoint: trimmedApiEndpoint,
            apiKey: trimmedApiKey,
            modelName: trimmedModelName,
            excludingId: editingModel?.id
        )
        
        if !validationErrors.isEmpty {
            showingAlert = true
            return
        }
        
        isSaving = true
        
        // Simulate a brief save operation for better UX
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            if let editing = editingModel {
                // Update existing model
                let updatedModel = CustomCloudModel(
                    id: editing.id,
                    name: generatedName,
                    displayName: trimmedDisplayName,
                    description: "Custom transcription model",
                    apiEndpoint: trimmedApiEndpoint,
                    apiKey: trimmedApiKey,
                    modelName: trimmedModelName,
                    isMultilingual: isMultilingual
                )
                customModelManager.updateCustomModel(updatedModel)
            } else {
                // Add new model
                let customModel = CustomCloudModel(
                    name: generatedName,
                    displayName: trimmedDisplayName,
                    description: "Custom transcription model",
                    apiEndpoint: trimmedApiEndpoint,
                    apiKey: trimmedApiKey,
                    modelName: trimmedModelName,
                    isMultilingual: isMultilingual
                )
                customModelManager.addCustomModel(customModel)
            }
            
            onModelAdded()
            
            // Reset form and collapse
            withAnimation(.easeOut(duration: 0.2)) {
                isExpanded = false
                clearForm()
                isSaving = false
            }
        }
    }
}

struct FormField: View {
    let title: String
    @Binding var text: String
    let placeholder: String
    var isSecure: Bool = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).inkCaption().accessibilityHidden(true)
            InkField(placeholder, text: $text, isSecure: isSecure).accessibilityLabel(title)
        }
    }
} 