import SwiftUI

struct MetricCard: View {
    let title: String
    let value: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).inkCaption().lineLimit(1)
            Text(value)
                .ink(36, .heavy, tracking: -0.05, line: 38)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .accessibilityElement(children: .combine)
    }
}
