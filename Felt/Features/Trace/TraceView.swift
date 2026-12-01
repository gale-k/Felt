import Charts
import SwiftData
import SwiftUI

private enum TracePeriod: String, CaseIterable, Identifiable {
    case week = "Last 7 days"
    case month = "Last 30 days"
    case quarter = "Last 90 days"
    case all = "All time"

    var id: Self { self }

    func contains(_ date: Date, now: Date, calendar: Calendar) -> Bool {
        let days: Int
        switch self {
        case .week: days = 7
        case .month: days = 30
        case .quarter: days = 90
        case .all: return true
        }
        let today = calendar.startOfDay(for: now)
        guard let start = calendar.date(byAdding: .day, value: 1 - days, to: today),
              let end = calendar.date(byAdding: .day, value: 1, to: today) else { return false }
        return date >= start && date < end
    }
}

struct TraceView: View {
    var viewEntry: (UUID) -> Void

    @Environment(\.calendar) private var calendar
    @Environment(\.sensitivePolicy) private var privacy
    @Environment(PrivateJournalAccess.self) private var privateAccess
    @Query(sort: \JournalEntry.occurredAt, order: .reverse) private var entries: [JournalEntry]
    @State private var period: TracePeriod = .month
    @State private var dayWeighted = false
    @State private var selectedDate: Date?

    var body: some View {
        let now = Date.now
        let inPeriod = entries.filter { period.contains($0.occurredAt, now: now, calendar: calendar) }
        let recorded = inPeriod.compactMap { entry -> EntryContent? in
            let content = entry.content
            return privacy.allows(content, on: .statistics, unlocked: privateAccess.isUnlocked,
                                  readable: entry.historyIsReadable) ? content : nil
        }
        let shareable = inPeriod.compactMap { entry -> EntryContent? in
            let content = entry.content
            return privacy.allows(content, on: .sharedReport, readable: entry.historyIsReadable) ? content : nil
        }
        let readings = recorded.compactMap { entry in
            entry.mood.map {
                JournalAnalytics.MoodReading(id: entry.entryID, date: entry.occurredAt, score: $0.score)
            }
        }
        FeltPage {
            FeltHeading(title: "trace.", subtitle: "Every day leaves a trace.", accent: FeltTheme.trace)
            Picker("Date range", selection: $period) {
                ForEach(TracePeriod.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.menu)
            .tint(FeltTheme.trace)
            .onChange(of: period) { _, _ in selectedDate = nil }

            if recorded.isEmpty {
                FeltEmpty(title: "Nothing recorded in this period",
                          description: "Your patterns will appear as you log more.",
                          symbol: "chart.xyaxis.line", accent: FeltTheme.trace)
            } else {
                if !readings.isEmpty {
                    moodChart(readings, recorded: recorded)
                    moodDistribution(readings)
                }
                countsCard("Emotions", symbol: "heart", values: recorded.flatMap(\.emotions).map { ($0.id, $0.name) })
                countsCard("Activities", symbol: "figure.walk", values: recorded.flatMap(\.activities).map { ($0.id, $0.name) })
                measurementCard(recorded.flatMap(\.measurements))
                MoodAssociations(entries: recorded)
                FeltCard {
                    Label("Journal", systemImage: "book").font(.headline)
                    LabeledContent("Entries", value: recorded.count.formatted())
                    LabeledContent("Words written", value: recorded.reduce(0) { $0 + $1.note.split(whereSeparator: \.isWhitespace).count }.formatted())
                }
                .font(.subheadline)
            }
            if !shareable.isEmpty {
                ShareLink(item: report(for: shareable)) { Label("Share summary", systemImage: "square.and.arrow.up") }
            }
        }
    }

    private func report(for entries: [EntryContent]) -> String {
        let scores = entries.compactMap { $0.mood.map { Double($0.score) } }
        var lines = ["Felt · \(period.rawValue)", "Journal entries: \(entries.count)"]
        if let average = JournalAnalytics.mean(scores) {
            lines.append("Average mood: \(average.formatted(.number.precision(.fractionLength(0...2)))) / 5")
        }
        return lines.joined(separator: "\n")
    }

    private func moodChart(_ readings: [JournalAnalytics.MoodReading], recorded: [EntryContent]) -> some View {
        let daily = JournalAnalytics.dailyMood(readings, calendar: calendar)
        let average = dayWeighted
            ? JournalAnalytics.dayWeighted(readings, calendar: calendar)
            : JournalAnalytics.entryWeighted(readings)
        return FeltCard {
            Label("Mood over time", systemImage: "chart.xyaxis.line")
                .font(.headline)
                .foregroundStyle(FeltTheme.ink)
            if let average {
                Text("\(average.formatted(.number.precision(.fractionLength(0...2)))) / 5")
                    .font(.system(.title2, design: .serif, weight: .semibold))
                    .foregroundStyle(FeltTheme.trace)
                    .accessibilityLabel("Average mood \(average.formatted(.number.precision(.fractionLength(0...2)))) out of five")
            }
            Chart {
                ForEach(daily) { reading in
                    PointMark(x: .value("Day", reading.day, unit: .day), y: .value("Average mood", reading.average))
                        .symbolSize(36)
                        .foregroundStyle(FeltTheme.trace)
                        .accessibilityLabel(reading.day.formatted(date: .abbreviated, time: .omitted))
                        .accessibilityValue("\(reading.average.formatted(.number.precision(.fractionLength(0...2)))) out of five, \(reading.count) entries")
                }
                if let day = selectedDay(in: daily) {
                    RuleMark(x: .value("Selected day", day, unit: .day))
                        .foregroundStyle(FeltTheme.trace.opacity(0.36))
                }
            }
            .chartYScale(domain: 1...5)
            .chartYAxis { AxisMarks(values: [1, 2, 3, 4, 5]) }
            .chartXSelection(value: $selectedDate)
            .frame(height: 155)
            .padding(.vertical, 4)
            // Separate points preserve gaps on days without recorded mood.
            if let day = selectedDay(in: daily) {
                Text(day, format: .dateTime.weekday(.wide).day().month(.wide))
                    .font(.subheadline.weight(.semibold))
                ForEach(recorded.filter { calendar.isDate($0.occurredAt, inSameDayAs: day) && $0.mood != nil },
                        id: \.entryID) { entry in
                    Button { viewEntry(entry.entryID) } label: { EntryRow(content: entry) }.buttonStyle(.plain)
                }
            }
            Toggle("Weight each day equally", isOn: $dayWeighted)
                .font(.subheadline)
            Text(dayWeighted ? "Each day with a check-in counts once." : "Each mood check-in counts once.")
                .font(.caption)
                .foregroundStyle(FeltTheme.mutedInk)
        }
    }

    private func selectedDay(in daily: [JournalAnalytics.DailyMood]) -> Date? {
        guard let selectedDate else { return nil }
        return daily.first { calendar.isDate($0.day, inSameDayAs: selectedDate) }?.day
    }

    private func moodDistribution(_ readings: [JournalAnalytics.MoodReading]) -> some View {
        FeltCard {
            Text("Mood distribution").font(.headline)
            ForEach(MoodCategory.allCases.reversed()) { category in
                let count = readings.filter { $0.score == category.score }.count
                HStack(spacing: 9) {
                    MoodGlyph(score: category.score, colorHex: category.colorHex, size: 25)
                    Text(category.name).frame(minWidth: 44, alignment: .leading)
                    ProgressView(value: Double(count), total: Double(readings.count))
                        .tint(FeltTheme.color(category.colorHex))
                        .accessibilityHidden(true)
                    Text(count.formatted())
                        .monospacedDigit()
                        .foregroundStyle(FeltTheme.mutedInk)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .font(.subheadline)
    }

    @ViewBuilder
    private func countsCard(_ title: String, symbol: String, values: [(UUID, String)]) -> some View {
        if !values.isEmpty {
            let groups = Dictionary(grouping: values, by: { $0.0 }).values.sorted {
                if $0.count == $1.count { return ($0.first?.1 ?? "") < ($1.first?.1 ?? "") }
                return $0.count > $1.count
            }
            FeltCard {
                Label(title, systemImage: symbol).font(.headline)
                ForEach(groups.prefix(6).compactMap { group in group.first.map { (id: $0.0, label: $0.1, count: group.count) } }, id: \.id) {
                    LabeledContent($0.label, value: $0.count.formatted())
                }
            }
            .font(.subheadline)
        }
    }

    private struct MeasurementSeries: Hashable {
        let id: UUID
        let name: String
        let unit: String
        let min: Double?
        let max: Double?
        let step: Double
    }

    @ViewBuilder
    private func measurementCard(_ observations: [MeasurementObservation]) -> some View {
        if !observations.isEmpty {
            // Different recorded scales and units stay separate even when they share a definition ID.
            let groups = Dictionary(grouping: observations) {
                MeasurementSeries(id: $0.id, name: $0.name, unit: $0.unit, min: $0.configuration.min,
                                  max: $0.configuration.max, step: $0.configuration.step)
            }
            FeltCard {
                Label("Measurements", systemImage: "gauge.with.dots.needle.50percent").font(.headline)
                ForEach(groups.keys.sorted { ($0.name, $0.unit, $0.min ?? -.infinity) < ($1.name, $1.unit, $1.min ?? -.infinity) }, id: \.self) { key in
                    let values = groups[key, default: []].map(\.value)
                    if let average = JournalAnalytics.mean(values) {
                        let number = average.formatted(.number.precision(.fractionLength(0...2)))
                        VStack(alignment: .leading, spacing: 4) {
                            LabeledContent(key.name, value: key.unit.isEmpty ? number : "\(number) \(key.unit)")
                            Text("Average · \(values.count) readings")
                                .font(.caption)
                                .foregroundStyle(FeltTheme.mutedInk)
                        }
                    }
                }
            }
            .font(.subheadline)
        }
    }
}
