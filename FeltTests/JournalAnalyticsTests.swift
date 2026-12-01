import Foundation
import XCTest
@testable import Felt

final class JournalAnalyticsTests: XCTestCase {
    func testWeightingAndMissingDays() throws {
        let calendar = try calendar(timeZone: "Europe/London")
        let firstDay = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 3, day: 29, hour: 10)))
        let anotherDay = try XCTUnwrap(calendar.date(byAdding: .day, value: 2, to: firstDay))
        let readings = [
            JournalAnalytics.MoodReading(id: UUID(), date: firstDay, score: 1),
            JournalAnalytics.MoodReading(id: UUID(), date: firstDay.addingTimeInterval(3600), score: 1),
            JournalAnalytics.MoodReading(id: UUID(), date: anotherDay, score: 5)
        ]

        XCTAssertEqual(try XCTUnwrap(JournalAnalytics.entryWeighted(readings)), 7.0 / 3, accuracy: 0.0001)
        XCTAssertEqual(JournalAnalytics.dayWeighted(readings, calendar: calendar), 3)
        XCTAssertEqual(JournalAnalytics.dailyMood(readings, calendar: calendar).map(\.count), [2, 1])
        XCTAssertNil(JournalAnalytics.entryWeighted([]))
        XCTAssertNil(JournalAnalytics.dayWeighted([], calendar: calendar))
    }

    func testStreakUsesCivilDaysAcrossDaylightSaving() throws {
        let calendar = try calendar(timeZone: "Europe/London")
        let beforeClockChange = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 3, day: 28, hour: 17)))
        let clockChange = try XCTUnwrap(calendar.date(byAdding: .day, value: 1, to: beforeClockChange))
        let today = try XCTUnwrap(calendar.date(byAdding: .day, value: 2, to: beforeClockChange))
        XCTAssertEqual(JournalAnalytics.streak([beforeClockChange, beforeClockChange, clockChange], asOf: today, calendar: calendar), 2)
        XCTAssertEqual(JournalAnalytics.streak([beforeClockChange], asOf: today, calendar: calendar), 0)
    }

    func testMeasurementSeriesKeepsRenamedReadingsAndSeparatesChangedScales() throws {
        let id = UUID()
        let original = MeasurementConfiguration(min: 0, max: 10, step: 1, unit: "points")
        let revised = MeasurementConfiguration(min: 0, max: 20, step: 0.5, unit: "points")
        func reading(_ name: String, configuration: MeasurementConfiguration, score: Int, value: Double) -> EntryContent {
            let mood = MoodSnapshot(id: UUID(), name: "Mood", icon: "", colorHex: "", score: score)
            let measurement = MeasurementObservation(id: id, name: name, icon: "", colorHex: "", value: value,
                                                     configuration: configuration)
            return EntryContent(mood: mood, measurements: [measurement])
        }
        let entries = [reading("New name", configuration: revised, score: 4, value: 12),
                       reading("New name", configuration: original, score: 3, value: 6),
                       reading("Old name", configuration: original, score: 2, value: 4),
                       reading("Old name", configuration: original, score: 1, value: 2)]
        let series = JournalAnalytics.measurementSeries(inNewestFirst: entries)
        XCTAssertEqual(series.count, 2)
        let historical = try XCTUnwrap(series.first { $0.id.configuration == original })
        let latest = try XCTUnwrap(series.first { $0.id.configuration == revised })
        XCTAssertEqual(historical.name, "New name")
        XCTAssertEqual(historical.values, [6, 4, 2])
        XCTAssertNotEqual(historical.label, latest.label)
        let correlation = JournalAnalytics.moodCorrelation(series: historical.id, in: entries)
        XCTAssertEqual(correlation.count, 3)
        XCTAssertEqual(try XCTUnwrap(correlation.coefficient), 1, accuracy: 0.0001)
        XCTAssertEqual(JournalAnalytics.moodCorrelation(series: latest.id, in: entries).count, 1)
    }

    func testDailyMoodSummaryPerformance() throws {
        let calendar = try calendar(timeZone: "Europe/London")
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2024, month: 1, day: 1, hour: 10)))
        // Three years of check-ins exercise daily grouping across leap days and clock changes.
        let days = (0..<1_095).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
        let readings = days.flatMap { day in
            (1...4).map { score in
                JournalAnalytics.MoodReading(id: UUID(), date: day.addingTimeInterval(Double(score) * 3_600), score: score)
            }
        }
        measure {
            XCTAssertEqual(JournalAnalytics.dailyMood(readings, calendar: calendar).count, 1_095)
        }
    }

    private func calendar(timeZone: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: timeZone))
        return calendar
    }
}
