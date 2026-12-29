import SwiftUI
import SwiftData
import KeyboardShortcuts

// ViewType enum with all cases
enum ViewType: String, CaseIterable {
    case metrics = "Dashboard"
    case transcribeAudio = "Transcribe Audio"
    case history = "History"
    case models = "AI Models"
    case enhancement = "Enhancement"
    case powerMode = "Power Mode"
    case permissions = "Permissions"
    case audioInput = "Audio Input"
    case dictionary = "Dictionary"
    case settings = "Settings"
    case license = "Mindmic Pro"
    
    var icon: InkIcon {
        switch self {
        case .metrics: return .gauge
        case .transcribeAudio: return .wave
        case .history: return .page
        case .models: return .layers
        case .enhancement: return .pencil
        case .powerMode: return .bolt
        case .permissions: return .shield
        case .audioInput: return .mic
        case .dictionary: return .book
        case .settings: return .sliders
        case .license: return .seal
        }
    }
}

struct DynamicSidebar: View {
    static let width: CGFloat = 200
    @Binding var selectedView: ViewType
    @AppStorage("powerModeUIFlag") private var powerModeUIFlag = false
    @StateObject private var licenseViewModel = LicenseViewModel()
    
    private var visibleViewTypes: [ViewType] {
        ViewType.allCases.filter { viewType in
            if viewType == .powerMode {
                return powerModeUIFlag
            }
            return true
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // App Header, below the window buttons
            HStack(spacing: 8) {
                Text("Mindmic")
                    .ink(26, .heavy, tracking: -0.05, line: 32)
                
                if case .licensed = licenseViewModel.licenseState {
                    Text("PRO")
                        .ink(12, .heavy, line: 16)
                        .foregroundStyle(Ink.onPink)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Ink.pink)
                }
            }
            .frame(height: 32)
            .padding(.leading, 20)
            .padding(.top, 54)
            .padding(.bottom, 26)
            
            // Navigation Items
            ForEach(visibleViewTypes, id: \.self) { viewType in
                DynamicSidebarButton(viewType: viewType, isSelected: selectedView == viewType) {
                    selectedView = viewType
                }
            }
            
            Spacer(minLength: 0)
        }
        .frame(width: Self.width)
        .frame(maxHeight: .infinity)
        .background(alignment: .trailing) { Rectangle().fill(Ink.ink).frame(width: 3) }
        .background(Ink.paper)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Pages")
    }
}

struct DynamicSidebarButton: View {
    let viewType: ViewType
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                InkSymbol(viewType.icon, weight: isSelected ? 2.4 : 2)
                Text(viewType.rawValue)
                    .font(InkFont.font(16, isSelected ? .heavy : .semibold))
                    .tracking(-0.16)
                    .lineLimit(1)
                    .fixedSize()
            }
            .padding(.leading, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 50)
            .foregroundStyle(isSelected ? Ink.onPink : Ink.ink)
            // The selected row runs over the line next to it.
            .background(isSelected ? Ink.pink : .clear)
            .background(alignment: .leading) {
                if isHovered && !isSelected { Ink.track.opacity(0.6).padding(.trailing, 3) }
            }
        }
        .buttonStyle(InkBareStyle())
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct ContentView: View {
    @EnvironmentObject private var whisperState: WhisperState
    @EnvironmentObject private var hotkeyManager: HotkeyManager
    @State private var selectedView: ViewType = .metrics
    @State private var hasLoadedData = false
    
    private var isSetupComplete: Bool {
        hasLoadedData &&
        whisperState.currentTranscriptionModel != nil &&
        hotkeyManager.selectedHotkey1 != .none &&
        AXIsProcessTrusted() &&
        CGPreflightScreenCaptureAccess()
    }

    var body: some View {
        HStack(spacing: 0) {
            DynamicSidebar(selectedView: $selectedView)
            detailView
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: WindowManager.smallestPage.width, minHeight: WindowManager.smallestPage.height)
        .background(Ink.paper)
        .foregroundStyle(Ink.ink)
        .inkNotices()
        .inkDialogs()
        // The pages run up to the top edge, behind the window buttons.
        .ignoresSafeArea(.container, edges: .top)
        .onAppear {
            hasLoadedData = true
        }
        // inside ContentView body:
        .onReceive(NotificationCenter.default.publisher(for: .navigateToDestination)) { notification in
            if let destination = notification.userInfo?["destination"] as? String {
                switch destination {
                case "Settings":
                    selectedView = .settings
                case "AI Models":
                    selectedView = .models
                case "Mindmic Pro":
                    selectedView = .license
                case "History":
                    selectedView = .history
                case "Permissions":
                    selectedView = .permissions
                case "Enhancement":
                    selectedView = .enhancement
                case "Transcribe Audio":
                    selectedView = .transcribeAudio
                case "Power Mode":
                    selectedView = .powerMode
                default:
                    break
                }
            }
        }
    }
    
    @ViewBuilder
    private var detailView: some View {
        switch selectedView {
        case .metrics:
            if isSetupComplete {
                MetricsView(skipSetupCheck: true)
            } else {
                MetricsSetupView()
                    .environmentObject(hotkeyManager)
            }
        case .models:
            ModelManagementView(whisperState: whisperState)
        case .enhancement:
            EnhancementSettingsView()
        case .transcribeAudio:
            AudioTranscribeView()
        case .history:
            TranscriptionHistoryView()
        case .audioInput:
            AudioInputSettingsView()
        case .dictionary:
            DictionarySettingsView(whisperPrompt: whisperState.whisperPrompt)
        case .powerMode:
            PowerModeView()
        case .settings:
            SettingsView()
                .environmentObject(whisperState)
        case .license:
            LicenseManagementView()
        case .permissions:
            PermissionsView()
        }
    }
}

 
