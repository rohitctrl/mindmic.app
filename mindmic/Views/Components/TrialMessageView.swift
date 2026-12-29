import SwiftUI

struct TrialMessageView: View {
    let message: String
    let type: MessageType
    var onAddLicenseKey: (() -> Void)? = nil
    
    enum MessageType {
        case warning
        case expired
        case info
    }
    
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                InkSymbol(.info, size: 24)
                
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).ink(17, .bold, tracking: -0.015, line: 20)
                    Text(message)
                        .ink(14, line: 18)
                        .foregroundStyle(noteColor)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                
                InkButton("Enter License", kind: type == .expired ? .onInk : .outlined, size: .medium) {
                    onAddLicenseKey?()
                }
                InkButton("Buy License", kind: type == .expired ? .filledOnInk : .filled, size: .medium) {
                    NSWorkspace.shared.open(AppLinks.purchase)
                }
            }
            .padding(.leading, 36)
            .padding(.trailing, 24)
            .padding(.vertical, 10)
            .frame(minHeight: 63)
            .foregroundStyle(textColor)
            .inkOnPink(type == .warning)
            .background(backgroundColor)
            InkRule(3)
        }
        // A scrolling page that starts at the title bar also reaches behind it, and would take the clicks.
        .zIndex(1)
    }
    
    private var title: String {
        switch type {
        case .warning: return "Trial Ending Soon"
        case .expired: return "Trial Expired"
        case .info: return "Trial Active"
        }
    }
    
    private var backgroundColor: Color {
        switch type {
        case .warning: return Ink.pink
        case .expired: return Ink.ink
        case .info: return Ink.paper
        }
    }
    
    private var textColor: Color {
        switch type {
        case .warning: return Ink.onPink
        case .expired: return Ink.onInk
        case .info: return Ink.ink
        }
    }
    
    private var noteColor: Color {
        type == .info ? Ink.soft : textColor
    }
}
