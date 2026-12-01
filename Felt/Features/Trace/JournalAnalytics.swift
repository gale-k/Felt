import Foundation

enum JournalAnalytics {
    /// A rename keeps the same series. A change to the recorded scale creates another.
    struct MeasurementSeriesKey: Hashable {
        let definitionID: UUID
        let configuration: MeasurementConfiguration

        init(_ observation: MeasurementObservation) {
            definitionID = observation.id
            configuration = observation.configuration
        }
    }

    struct MeasurementSeries: Identifiable {
        let id: MeasurementSeriesKey
        let name: String
        let label: String
        let values: [Double]
    }

    static func measurementSeries(inNewestFirst entries: [EntryContent]) -> [MeasurementSeries] {
        let groups = Dictionary(grouping: entries.flatMap(\.measurements), by: MeasurementSeriesKey.init)
        let byID = Dictionary(grouping: groups.keys, by: \.definitionID)
        return groups.compactMap { key, observations -> MeasurementSeries? in
            guard let name = observations.first?.name else { return nil }
            let configuration = key.configuration
            let format = FloatingPointFormatStyle<Double>.number.precision(.significantDigits(1...17))
            let settings = [configuration.unit.isEmpty ? nil : configuration.unit,
                            configuration.min.map { "min \($0.formatted(format))" },
                            configuration.max.map { "max \($0.formatted(format))" },
                            "step \(configuration.step.formatted(format))"].compactMap { $0 }
            // Show the scale when the picker has more than one version of an item.
            let label = byID[key.definitionID, default: []].count > 1 ? "\(name) (\(settings.joined(separator: ", ")))" : name
            return .init(id: key, name: name, label: label, values: observations.map(\.value))
        }.sorted {
            let order = $0.label.localizedStandardCompare($1.label)
            return order == .orderedSame ? $0.id.definitionID.uuidString < $1.id.definitionID.uuidString : order == .orderedAscending
        }
    }

    struct MoodReading: Identifiable, Equatable {
        let id: UUID
        let date: Date
        let score: Int
    }

    struct DailyMood: Identifiable, Equatable {
        var id: Date { day }
        let day: Date
        let average: Double
        let count: Int
    }

    /// Missing data stays absent. Each averaging method deliberately counts different units.
    static func mean(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }

    static func entryWeighted(_ readings: [MoodReading]) -> Double? {
        mean(readings.map { Double($0.score) })
    }

    static func dayWeighted(_ readings: [MoodReading], calendar: Calendar) -> Double? {
        mean(dailyMood(readings, calendar: calendar).map(\.average))
    }

    static func dailyMood(_ readings: [MoodReading], calendar: Calendar) -> [DailyMood] {
        Dictionary(grouping: readings) { calendar.startOfDay(for: $0.date) }
            .compactMap { (day, entries) in
                entryWeighted(entries).map { DailyMood(day: day, average: $0, count: entries.count) }
            }
            .sorted { $0.day < $1.day }
    }

    static func streak(_ dates: [Date], asOf now: Date, calendar: Calendar) -> Int {
        let days = Set(dates.map { calendar.startOfDay(for: $0) })
        var day = calendar.startOfDay(for: now)
        var count = 0
        if !days.contains(day), let yesterday = calendar.date(byAdding: .day, value: -1, to: day) {
            day = yesterday
        }
        while days.contains(day) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }
}
