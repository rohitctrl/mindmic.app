import SwiftUI

struct AnnouncementView: View {
    let title: String
    let description: String
    let onClose: () -> Void
    let onLearnMore: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                Text(title)
                    .ink(24, .heavy, tracking: -0.045, line: 24)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)

                InkCross(name: "Close", action: onClose)
            }

            if !description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                ScrollView {
                    Text(description)
                        .ink(14, line: 19)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .inkScroll()
                .frame(maxHeight: 120)
                .padding(.top, 9)
            }

            HStack(spacing: 8) {
                InkButton("Learn more", size: .medium, height: 38, action: onLearnMore)
                InkButton("Dismiss", kind: .outlined, size: .medium, height: 38, action: onClose)
            }
            .padding(.top, 14)
        }
        .padding(EdgeInsets(top: 18, leading: 19, bottom: 19, trailing: 19))
        .frame(width: 420)
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(Ink.ink)
        .background(Ink.paper)
        .overlay { Rectangle().strokeBorder(Ink.ink, lineWidth: 2) }
    }
}

/// A plain cross that closes a small window.
private struct InkCross: View {
    let name: String
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            InkSymbol(.cross, size: 14, weight: 2.6)
                .frame(width: 26, height: 26)
                .foregroundStyle(isHovered ? Ink.onPink : Ink.ink)
                .background(isHovered ? Ink.pink : .clear)
        }
        .buttonStyle(InkBareStyle())
        .onHover { isHovered = $0 }
        .accessibilityLabel(name)
        // The cross itself lines up with the text, not its larger click area.
        .padding(-6)
    }
}
