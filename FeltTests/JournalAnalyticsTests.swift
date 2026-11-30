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
