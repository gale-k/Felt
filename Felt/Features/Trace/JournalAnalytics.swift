import Foundation

enum JournalAnalytics {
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
