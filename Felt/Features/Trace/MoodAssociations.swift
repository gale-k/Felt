import SwiftUI

extension JournalAnalytics {
    /// Only scored entries contribute to either comparison.
    static func moodGroups(activityID: UUID, in entries: [EntryContent]) -> (with: [Double], without: [Double]) {
        var present: [Double] = []
        var absent: [Double] = []
        for entry in entries {
            guard let score = entry.mood?.score else { continue }
            if entry.activities.contains(where: { $0.id == activityID }) { present.append(Double(score)) }
            else { absent.append(Double(score)) }
        }
        return (present, absent)
    }

    /// Pair values recorded on the same entry and the same measurement scale.
    static func moodCorrelation(series: MeasurementSeriesKey, in entries: [EntryContent]) -> (count: Int, coefficient: Double?) {
        let pairs = entries.compactMap { entry -> (Double, Double)? in
            guard let score = entry.mood?.score,
                  let value = entry.measurements.first(where: { MeasurementSeriesKey($0) == series })?.value
            else { return nil }
            return (value, Double(score))
        }
        let count = pairs.count
        guard count >= 3, let x = mean(pairs.map { $0.0 }), let y = mean(pairs.map { $0.1 }) else { return (count, nil) }
        var cross = 0.0
        var xx = 0.0
        var yy = 0.0
        for pair in pairs {
            let dx = pair.0 - x
            let dy = pair.1 - y
            cross += dx * dy
            xx += dx * dx
            yy += dy * dy
        }
        let coefficient = cross / (sqrt(xx) * sqrt(yy))
        return (count, coefficient.isFinite ? min(1, max(-1, coefficient)) : nil)
    }
}

struct MoodAssociations: View {
    private enum Metric: Hashable {
        case activity(UUID), measurement(JournalAnalytics.MeasurementSeriesKey)
    }

    @State private var metric: Metric?
    let entries: [EntryContent]
    let measurements: [JournalAnalytics.MeasurementSeries]

    var body: some View {
        let activities = latest(entries.flatMap(\.activities)).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        let available = Set(activities.map { Metric.activity($0.id) } + measurements.map { Metric.measurement($0.id) })
        let selection = Binding<Metric?>(get: { metric.flatMap { available.contains($0) ? $0 : nil } },
                                         set: { metric = $0 })
        if entries.contains(where: { $0.mood != nil }) && (!activities.isEmpty || !measurements.isEmpty) {
            FeltCard {
                FeltSectionTitle(title: "Mood associations")
                Picker("Compare with mood", selection: selection) {
                    Text("Choose a record").tag(nil as Metric?)
                    Section("Activities") {
                        ForEach(activities) { value in
                            Text(value.name).tag(Optional(Metric.activity(value.id)))
                        }
                    }
                    Section("Measurements") {
                        ForEach(measurements) { value in
                            Text(value.label).tag(Optional(Metric.measurement(value.id)))
                        }
                    }
                }
                .pickerStyle(.menu)
                .tint(FeltTheme.trace)
                switch selection.wrappedValue {
                case .activity(let id) where activities.contains(where: { $0.id == id }):
                    let comparison = JournalAnalytics.moodGroups(activityID: id, in: entries)
                    average("With activity", scores: comparison.with)
                    average("Without activity", scores: comparison.without)
                    footnote("Each average uses entries with a mood in this date range.")
                case .measurement(let id):
                    let result = JournalAnalytics.moodCorrelation(series: id, in: entries)
                    if let coefficient = result.coefficient {
                        LabeledContent("Correlation", value: coefficient.formatted(.number.precision(.fractionLength(2))))
                        footnote("\(result.count) paired readings on the same scale. This describes an association.")
                    } else {
                        footnote("Correlation needs at least three paired readings with variation in both values.")
                    }
                default:
                    EmptyView()
                }
            }
        }
    }

    private func latest<Item: Identifiable>(_ items: [Item]) -> [Item] {
        var seen = Set<Item.ID>()
        return items.filter { seen.insert($0.id).inserted }
    }

    private func average(_ title: String, scores: [Double]) -> some View {
        let value = JournalAnalytics.mean(scores)?.formatted(.number.precision(.fractionLength(0...2)))
        return LabeledContent(title, value: value.map { "\($0) / 5 · \(scores.count) entries" } ?? "No entries")
    }

    private func footnote(_ text: String) -> some View {
        Text(text).font(.caption).foregroundStyle(FeltTheme.mutedInk)
    }
}
