import SwiftUI

struct TimeEfficiencyView: View {
    // MARK: - Properties
    
    private let totalRecordedTime: TimeInterval
    private let estimatedTypingTime: TimeInterval
    @Environment(\.colorScheme) private var colorScheme
    
    // Computed properties for efficiency metrics
    private var timeSaved: TimeInterval {
        estimatedTypingTime - totalRecordedTime
    }
    
    private var efficiencyMultiplier: Double {
        guard totalRecordedTime > 0 else { return 0 }
        let multiplier = estimatedTypingTime / totalRecordedTime
        return round(multiplier * 10) / 10  // Round to 1 decimal place
    }
    
    private var efficiencyMultiplierFormatted: String {
        String(format: "%.1fx", efficiencyMultiplier)
    }
    
    // MARK: - Initializer
    
    init(totalRecordedTime: TimeInterval, estimatedTypingTime: TimeInterval) {
        self.totalRecordedTime = totalRecordedTime
        self.estimatedTypingTime = estimatedTypingTime
    }
    
    // MARK: - Body
    
    var body: some View {
        VStack(spacing: 0) {
            headerSection
            InkRule(3)
            VStack(spacing: 14) {
                bottomSection
                timeComparisonSection
            }
            .padding(.horizontal, 36)
            .padding(.top, 18)
            .padding(.bottom, 16)
            InkRule(2)
        }
    }
    
    // MARK: - Subviews
    
    /// The number is printed in green over a pink disc.
    private var headerSection: some View {
        let isDark = colorScheme == .dark
        let disc = InkArt(
            pink: InkPlate([.fill(.dot(isDark ? 316 : 452, 132, 168))]),
            green: InkPlate([]),
            pinkInk: isDark ? Color(red: 0.76, green: 0.24, blue: 0.48) : Ink.print
        )
        return ZStack(alignment: .topLeading) {
            InkPrintView(art: disc, anchor: .topLeading)
            Text(efficiencyMultiplierFormatted)
                .font(InkFont.font(226, .heavy))
                .tracking(-0.075 * 226)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 480, alignment: .leading)
                .frame(height: 190)
                .foregroundStyle(Ink.green)
                .blendMode(isDark ? .screen : .multiply)
                .offset(x: 24, y: 52)
            Text("You are")
                .ink(34, .heavy, tracking: -0.045, line: 36)
                .offset(x: 38, y: 30)
            InkTitle("Faster", "with Mindmic", size: 34, tracking: -0.045, leading: 33 / 34)
                .offset(x: 506, y: 151)
        }
        .frame(height: 243, alignment: .topLeading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .compositingGroup()
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("You are \(efficiencyMultiplierFormatted) Faster with Mindmic")
        .accessibilityAddTraits(.isHeader)
    }
    
    private var timeComparisonSection: some View {
        let longest = max(totalRecordedTime, estimatedTypingTime, 1)
        return VStack(spacing: 0) {
            TimeBlockView(duration: totalRecordedTime, label: "Speaking time", share: totalRecordedTime / longest, color: Ink.hot)
            TimeBlockView(duration: estimatedTypingTime, label: "Typing time", share: estimatedTypingTime / longest, color: Ink.green)
        }
    }
    
    private var bottomSection: some View {
        HStack(alignment: .bottom, spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                Text("You've saved").inkCaption()
                Text(formatDuration(timeSaved))
                    .ink(44, .heavy, tracking: -0.05, line: 42)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 16)
            InkButton("Feedback or Issues?", icon: .help, kind: .outlined, size: .medium) {
                EmailSupport.openSupportEmail()
            }
            CopySystemInfoButton()
        }
    }
    
    // MARK: - Utility Methods
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute, .second]
        formatter.unitsStyle = .abbreviated
        return formatter.string(from: duration) ?? ""
    }
}

// MARK: - Helper Struct

/// One time as a number and as a bar, on a strip of dots that is as long as the longest time.
struct TimeBlockView: View {
    let duration: TimeInterval
    let label: String
    let share: Double
    let color: Color
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute, .second]
        formatter.unitsStyle = .abbreviated
        return formatter.string(from: duration) ?? ""
    }
    
    var body: some View {
        HStack(spacing: 14) {
            Text(label)
                .inkCaption()
                .frame(width: 102, alignment: .leading)
            Text(formatDuration(duration))
                .ink(19, .heavy, tracking: -0.03)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: 112, alignment: .leading)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    InkTone(spacing: 7) { _, _ in 0.34 }
                    Rectangle().fill(color).frame(width: proxy.size.width * share)
                }
            }
            .frame(height: 22)
            .clipped()
        }
        .frame(height: 29)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Copy System Info Button
private struct CopySystemInfoButton: View {
    @State private var isCopied: Bool = false

    var body: some View {
        InkButton(icon: isCopied ? .tick : .copy, name: "Copy system information") {
            copySystemInfo()
        }
    }

    private func copySystemInfo() {
        SystemInfoService.shared.copySystemInfoToClipboard()
        isCopied = true

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            isCopied = false
        }
    }
}
