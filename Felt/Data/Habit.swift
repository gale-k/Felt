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

    /// A rule-only edit also advances the habit's sync timestamp.
    func update(name: String) {
        self.name = name
        modifiedAt = .now
    }

    // Merge-derived matches are part of the synced goal configuration.
    func markLogRuleChanged(at date: Date) { modifiedAt = max(modifiedAt, date) }

    /// Remote edits preserve the creation date and the original edit time.
    func applySynced(name: String, symbol: String, archived: Bool, modifiedAt: Date) {
        self.name = name
        self.symbol = symbol
        isArchived = archived
        self.modifiedAt = modifiedAt
    }
}

enum HabitLogRule: Codable, Equatable {
    case anyEntry
    case observations([UUID])
    case untickWhenLogged([UUID])

    var itemIDs: [UUID]? {
        switch self {
        case .anyEntry: nil
        case .observations(let ids), .untickWhenLogged(let ids): ids
        }
    }
}

/// One rule per habit. An additive model keeps the earlier SwiftData schemas intact.
@Model
final class HabitLogLink {
    private(set) var habitID = UUID()
    private var matchesAnyEntry = false
    private var definitionIDs: [UUID] = []

    var rule: HabitLogRule { matchesAnyEntry ? .anyEntry : .observations(definitionIDs) }

    func rule(unticksWhenLogged: Bool) -> HabitLogRule {
        if unticksWhenLogged && !matchesAnyEntry { return .untickWhenLogged(definitionIDs) }
        return rule
    }

    init(habitID: UUID, rule: HabitLogRule) {
        self.habitID = habitID
        apply(rule)
    }

    func apply(_ rule: HabitLogRule) {
        // Canonical ordering keeps CloudKit digests stable across selection order.
        switch rule {
        case .anyEntry:
            matchesAnyEntry = true
            definitionIDs = []
        case .observations(let ids), .untickWhenLogged(let ids):
            matchesAnyEntry = false
            definitionIDs = Set(ids).sorted { $0.uuidString < $1.uuidString }
        }
    }
}

/// The rule direction is additive so stores written by V6 keep their original schema.
@Model
final class HabitLogUntick {
    private(set) var habitID = UUID()

    init(habitID: UUID) {
        self.habitID = habitID
    }
}

/// A particular goal continues following its original item after a merge.
/// The recorded cutoff preserves the meaning of older journal entries.
struct HabitLogReplacement: Codable, Hashable {
    let selectedID: UUID
    let replacementID: UUID
    let startsAt: Date

    private struct Key: Hashable {
        let selected: UUID
        let replacement: UUID
    }

    static func normalized(_ entries: [Self], selectedIDs: Set<UUID>) -> [Self] {
        let eligible = entries.filter { selectedIDs.contains($0.selectedID) && $0.selectedID != $0.replacementID }
        let groups = Dictionary(grouping: eligible) { Key(selected: $0.selectedID, replacement: $0.replacementID) }
        // Keep the earliest start if more than one device recorded the same continuation.
        return groups.values.compactMap { $0.min { $0.startsAt < $1.startsAt } }.sorted {
            ($0.selectedID.uuidString, $0.replacementID.uuidString) < ($1.selectedID.uuidString, $1.replacementID.uuidString)
        }
    }
}

@Model
final class HabitLogContinuation {
    private(set) var habitID = UUID()
    private var selectedID = UUID()
    private var replacementID = UUID()
    private var startsAt = Date.distantPast

    var replacement: HabitLogReplacement { .init(selectedID: selectedID, replacementID: replacementID, startsAt: startsAt) }

    init(habitID: UUID, replacement: HabitLogReplacement) {
        self.habitID = habitID
        selectedID = replacement.selectedID
        replacementID = replacement.replacementID
        startsAt = replacement.startsAt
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
        let fields = civilComponents(for: date, calendar: calendar)
        return "\(fields.era ?? 1):\(fields.year ?? 1):\(fields.month ?? 1):\(fields.day ?? 1)"
    }

    static func civilComponents(for date: Date, calendar: Calendar) -> DateComponents {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        return gregorian.dateComponents([.era, .year, .month, .day], from: date)
    }
}
