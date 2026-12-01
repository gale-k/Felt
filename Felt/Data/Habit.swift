import Foundation
import SwiftData

/// The first schedule is daily from creation. Schedule versions can be added
/// independently of the existing history of day-keyed completions.
@Model
final class Habit {
    private(set) var id: UUID = UUID()
    private(set) var name = ""
    private(set) var symbol = "leaf"
    private(set) var createdAt: Date = Date.now
    private(set) var modifiedAt: Date = Date.now
    private(set) var isArchived = false

    init(name: String, symbol: String = "leaf", createdAt: Date = .now, id: UUID = UUID(),
         modifiedAt: Date? = nil, isArchived: Bool = false) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.symbol = symbol
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt ?? createdAt
        self.isArchived = isArchived
    }

    func isScheduled(on date: Date, calendar: Calendar = .current) -> Bool {
        !isArchived && calendar.startOfDay(for: date) >= calendar.startOfDay(for: createdAt)
    }

    func isComplete(on date: Date, completions: [HabitCompletion], calendar: Calendar = .current) -> Bool {
        let day = HabitCompletion.dayKey(for: date, calendar: calendar)
        return completions.contains { $0.habitID == id && $0.dayKey == day }
    }

    func setArchived(_ archived: Bool) {
        isArchived = archived
        modifiedAt = .now
    }

    /// Remote edits preserve the creation date and the original edit time.
    func applySynced(name: String, symbol: String, archived: Bool, modifiedAt: Date) {
        self.name = name
        self.symbol = symbol
        isArchived = archived
        self.modifiedAt = modifiedAt
    }
}

@Model
final class HabitCompletion {
    private(set) var id: UUID = UUID()
    private(set) var habitID: UUID = UUID()
    private(set) var dayKey = ""
    private(set) var completedAt: Date = Date.now
    private(set) var createdAt: Date = Date.now

    init(habitID: UUID, day: Date, calendar: Calendar) {
        self.habitID = habitID
        dayKey = Self.dayKey(for: day, calendar: calendar)
        completedAt = day
    }

    /// Keep the backed-up civil day without recalculating it in the restoring device's time zone.
    init(id: UUID, habitID: UUID, dayKey: String, completedAt: Date, createdAt: Date) {
        self.id = id
        self.habitID = habitID
        self.dayKey = dayKey
        self.completedAt = completedAt
        self.createdAt = createdAt
    }

    /// Preserve the recorded civil date across DST and device time-zone changes.
    static func dayKey(for date: Date, calendar: Calendar) -> String {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let fields = gregorian.dateComponents([.era, .year, .month, .day], from: date)
        return "\(fields.era ?? 1):\(fields.year ?? 1):\(fields.month ?? 1):\(fields.day ?? 1)"
    }
}
