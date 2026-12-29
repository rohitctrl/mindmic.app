import SwiftUI
import Charts

struct MetricsContent: View {
    let transcriptions: [Transcription]
    
    var body: some View {
        if transcriptions.isEmpty {
            emptyStateView
        } else {
            ScrollView {
                VStack(spacing: 0) {
                    TimeEfficiencyView(totalRecordedTime: totalRecordedTime, estimatedTypingTime: estimatedTypingTime)
                    
                    metricsGrid
                    
                    MindmicTrendChart(days: dailyTranscriptionCounts)
                }
            }
            .inkScroll()
            .background(Ink.paper)
        }
    }
    
    private var emptyStateView: some View {
        let sound = (0..<15).map { index in
            let isOdd = index % 2 == 1
            return InkPlate.Mark.fill(Path(CGRect(x: 64 + CGFloat(index) * 43, y: isOdd ? 418 : 412, width: 20, height: isOdd ? 24 : 36)))
        }
        let print = InkArt(
            pink: InkPlate([.fill(.dot(372, 430, 238))]),
            green: InkPlate(sound),
            dot: 10,
            slip: CGPoint(x: -28, y: 24)
        )
        return ZStack(alignment: .topLeading) {
            InkPrintView(art: print, designSize: CGSize(width: 740, height: 780), anchor: .center)
            InkTitle("No Transcriptions", "Yet", size: 84, tracking: -0.055, leading: 0.84)
                .padding(.leading, 36)
                .padding(.top, 38)
            Text("Start recording to see your metrics")
                .ink(18, line: 25)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.leading, 38)
                .padding(.bottom, 34)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
    }
    
    private var metricsGrid: some View {
        let cards: [(title: String, value: String, share: CGFloat)] = [
            ("Words Dictated", "\(totalWordsTranscribed)", 180),
            ("Mindmic Sessions", "\(transcriptions.count)", 170),
            ("Average Words/Minute", String(format: "%.1f", averageWordsPerMinute), 190),
            ("Words/Session", String(format: "%.1f", averageWordsPerSession), 200),
        ]
        return VStack(spacing: 0) {
            GeometryReader { proxy in
                HStack(spacing: 0) {
                    ForEach(Array(cards.enumerated()), id: \.offset) { index, card in
                        MetricCard(title: card.title, value: card.value)
                            .padding(.leading, index == 0 ? 36 : 20)
                            .padding(.trailing, 6)
                            .frame(width: proxy.size.width * card.share / 740, height: 90, alignment: .leading)
                            .overlay(alignment: .leading) {
                                if index > 0 { Rectangle().fill(Ink.ink).frame(width: 2) }
                            }
                    }
                }
            }
            .frame(height: 90)
            InkRule(2)
        }
    }
    
    // Computed properties for metrics
    private var totalWordsTranscribed: Int {
        transcriptions.reduce(0) { $0 + $1.text.split(separator: " ").count }
    }
    
    private var totalRecordedTime: TimeInterval {
        transcriptions.reduce(0) { $0 + $1.duration }
    }
    
    private var estimatedTypingTime: TimeInterval {
        let averageTypingSpeed: Double = 35 // words per minute
        let totalWords = Double(totalWordsTranscribed)
        let estimatedTypingTimeInMinutes = totalWords / averageTypingSpeed
        return estimatedTypingTimeInMinutes * 60
    }
    
    private var dailyTranscriptionCounts: [(date: Date, count: Int)] {
        let calendar = Calendar.current
        let now = Date()
        let thirtyDaysAgo = calendar.date(byAdding: .day, value: -29, to: now)!
        
        let dailyData = (0..<30).compactMap { dayOffset -> (date: Date, count: Int)? in
            guard let date = calendar.date(byAdding: .day, value: -dayOffset, to: now) else { return nil }
            let startOfDay = calendar.startOfDay(for: date)
            let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
            let count = transcriptions.filter { $0.timestamp >= startOfDay && $0.timestamp < endOfDay }.count
            return (date: startOfDay, count: count)
        }
        
        return dailyData.reversed()
    }
    
    private var averageWordsPerMinute: Double {
        guard totalRecordedTime > 0 else { return 0 }
        return Double(totalWordsTranscribed) / (totalRecordedTime / 60.0)
    }
    
    private var averageWordsPerSession: Double {
        guard !transcriptions.isEmpty else { return 0 }
        return Double(totalWordsTranscribed) / Double(transcriptions.count)
    }
}

/// Sessions per day as bars. Pointing at a day shows its number.
private struct MindmicTrendChart: View {
    let days: [(date: Date, count: Int)]
    @State private var pointedDay: Date?
    
    private var pointedText: String {
        guard let pointedDay, let day = days.first(where: { $0.date == pointedDay }) else { return "Sessions per day" }
        return "\(day.date.formatted(.dateTime.day().month())): \(day.count) \(day.count == 1 ? "session" : "sessions")"
    }
    
    /// The top of the scale is an even number, so the line in the middle is a whole number too.
    private var top: Int {
        let highest = max(4, days.map(\.count).max() ?? 0)
        return highest + highest % 2
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("30-Day Mindmic Trend").inkHeading()
                .accessibilityAddTraits(.isHeader)
            Text(pointedText).inkCaption()
                .padding(.top, 2)
            
            Chart {
                ForEach(days, id: \.date) { day in
                    BarMark(
                        x: .value("Date", day.date, unit: .day),
                        y: .value("Sessions", day.count),
                        width: .ratio(0.63)
                    )
                    .foregroundStyle(day.date == pointedDay ? Ink.hot : Ink.green)
                    .cornerRadius(0)
                    .accessibilityLabel(day.date.formatted(.dateTime.day().month(.wide)))
                    .accessibilityValue("\(day.count) sessions")
                }
            }
            .chartYScale(domain: 0...top)
            .chartXAxis {
                AxisMarks(values: days.enumerated().filter { $0.offset % 7 == 0 }.map(\.element.date)) { _ in
                    AxisValueLabel(format: .dateTime.day().month(), collisionResolution: .disabled)
                        .font(InkFont.font(13))
                        .foregroundStyle(Ink.soft)
                }
            }
            .chartYAxis {
                AxisMarks(position: .trailing, values: [0, top / 2, top]) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 1))
                        .foregroundStyle(value.index == 0 ? Ink.line : Ink.track)
                    AxisValueLabel()
                        .font(InkFont.font(13))
                        .foregroundStyle(Ink.soft)
                }
            }
            .chartOverlay { chart in
                GeometryReader { proxy in
                    Rectangle().fill(.clear).contentShape(Rectangle())
                        .onContinuousHover { phase in
                            guard case let .active(point) = phase, let frame = chart.plotFrame,
                                  let date: Date = chart.value(atX: point.x - proxy[frame].minX) else { return pointedDay = nil }
                            let day = Calendar.current.startOfDay(for: date)
                            pointedDay = days.contains { $0.date == day } ? day : nil
                        }
                }
                .accessibilityHidden(true)
            }
            .frame(height: 164)
            .padding(.top, 24)
        }
        .padding(.horizontal, 36)
        .padding(.top, 16)
        .padding(.bottom, 24)
    }
}
