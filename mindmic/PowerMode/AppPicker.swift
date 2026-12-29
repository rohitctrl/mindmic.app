import SwiftUI

// App Picker Sheet
struct AppPickerSheet: View {
    let installedApps: [(url: URL, name: String, bundleId: String, icon: NSImage)]
    @Binding var selectedAppConfigs: [AppConfig]
    @Binding var searchText: String
    let onDismiss: () -> Void
    
    var body: some View {
        InkSheet("Select Applications", width: 640, height: 600) {
            InkButton("Done", size: .medium, action: onDismiss)
                .keyboardShortcut(.defaultAction)
        } content: {
            HStack(spacing: 8) {
                InkField("Search applications...", text: $searchText, icon: .search, startsFocused: true)
                if !searchText.isEmpty {
                    InkButton(icon: .cross, name: "Clear", height: 40) { searchText = "" }
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 18)
            InkRule(2)
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100, maximum: 130), spacing: 12)], spacing: 12) {
                    ForEach(installedApps.sorted(by: { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }), id: \.bundleId) { app in
                        AppGridItem(
                            app: app,
                            isSelected: selectedAppConfigs.contains(where: { $0.bundleIdentifier == app.bundleId }),
                            action: { toggleAppSelection(app) }
                        )
                    }
                }
                .padding(24)
            }
            .inkScroll()
        }
    }
    
    private func toggleAppSelection(_ app: (url: URL, name: String, bundleId: String, icon: NSImage)) {
        if let index = selectedAppConfigs.firstIndex(where: { $0.bundleIdentifier == app.bundleId }) {
            selectedAppConfigs.remove(at: index)
        } else {
            let appConfig = AppConfig(bundleIdentifier: app.bundleId, appName: app.name)
            selectedAppConfigs.append(appConfig)
        }
    }
}

private struct AppGridItem: View {
    let app: (url: URL, name: String, bundleId: String, icon: NSImage)
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(nsImage: app.icon)
                    .resizable()
                    .frame(width: 40, height: 40)
                Text(app.name)
                    .ink(13, .semibold, line: 16)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .frame(height: 32, alignment: .top)
            }
            .padding(.horizontal, 8)
            .padding(.top, 12)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity)
            .foregroundStyle(isSelected ? Ink.onPink : Ink.ink)
            .background(isSelected ? Ink.pink : .clear)
            .overlay { Rectangle().strokeBorder(isSelected ? Ink.ink : Ink.line, lineWidth: isSelected ? 2 : 1) }
        }
        .buttonStyle(InkBareStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
