import SwiftUI

struct AppNotificationView: View {
    let title: String
    let type: NotificationType
    let duration: TimeInterval
    let onClose: () -> Void
    let onTap: (() -> Void)?
    /// A button for a question.
    var action: (title: String, run: () -> Void)?
    /// Runs when the user closes the notice, but not when its time is up.
    var onDecline: (() -> Void)?

    @State private var progress: Double = 1.0
    @State private var timer: Timer?
    @State private var isCloseHovered = false

    enum NotificationType {
        case error
        case warning
        case info
        case success

        fileprivate var icon: InkIcon {
            switch self {
            case .error: .cross
            case .warning: .warning
            case .info: .info
            case .success: .tick
            }
        }

        /// The square behind the icon.
        fileprivate var ground: Color {
            switch self {
            case .error: RecorderInk.pink
            case .warning: RecorderInk.text
            case .info: Ink.Shades.paper.fixed
            case .success: Ink.Shades.green.fixed
            }
        }

        /// What the icon means, for people who don't see it.
        fileprivate var name: String {
            switch self {
            case .error: "Error"
            case .warning: "Warning"
            case .info: "Info"
            case .success: "Success"
            }
        }
    }

    private static let iconWidth: CGFloat = 44

    var body: some View {
        HStack(spacing: 0) {
            InkSymbol(type.icon, size: 19, weight: type == .error || type == .success ? 2.8 : 2)
                .foregroundStyle(type == .success ? Ink.Shades.onGreen.fixed : RecorderInk.ground)
                .frame(width: Self.iconWidth)
                .frame(maxHeight: .infinity)
                .background(type.ground)
                .accessibilityLabel(type.name)

            // Single message text
            Text(title)
                .ink(12.5, .semibold, tracking: -0.015, line: 15)
                .lineLimit(3)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 7)
                .padding(.leading, 12)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)

            if let action {
                Button {
                    onClose()
                    action.run()
                } label: {
                    Text(action.title)
                        .ink(12.5, .semibold, tracking: -0.015, line: 15)
                        .foregroundStyle(RecorderInk.ground)
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .background(RecorderInk.pink)
                }
                .buttonStyle(InkBareStyle())
            }

            Button {
                onDecline?()
                onClose()
            } label: {
                InkSymbol(.cross, size: 10, weight: 2.4)
                    .foregroundStyle(isCloseHovered ? RecorderInk.pink : RecorderInk.text)
                    .frame(width: 38)
                    .frame(maxHeight: .infinity)
            }
            .buttonStyle(InkBareStyle())
            .onHover { isCloseHovered = $0 }
            .accessibilityLabel("Close")
        }
        .foregroundStyle(RecorderInk.text)
        .frame(width: 360)
        .fixedSize(horizontal: false, vertical: true)
        .background(RecorderInk.ground)
        // How long the notice still stays.
        .overlay(alignment: .bottomLeading) {
            Rectangle()
                .fill(RecorderInk.pink)
                .frame(width: (360 - Self.iconWidth) * max(0, progress), height: 2.5)
                .animation(.linear(duration: 0.1), value: progress)
                .padding(.leading, Self.iconWidth)
                .accessibilityHidden(true)
        }
        .onAppear {
            startProgressTimer()
        }
        .onDisappear {
            timer?.invalidate()
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if let onTap = onTap {
                onTap()
                onClose()
            }
        }
    }

    private func startProgressTimer() {
        let updateInterval: TimeInterval = 0.1
        let totalSteps = duration / updateInterval
        let stepDecrement = 1.0 / totalSteps

        timer = Timer.scheduledTimer(withTimeInterval: updateInterval, repeats: true) { _ in
            if progress > 0 {
                progress = max(0, progress - stepDecrement)
            } else {
                timer?.invalidate()
                timer = nil
            }
        }
    }
}
