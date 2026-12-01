import Foundation

struct HabitProgress {
    let hasLogLink: Bool
    let unticksWhenLogged: Bool
    let checkedOffToday: Bool
    let loggedToday: Bool
    let blockedToday: Bool
    let currentStreak: Int
    let bestStreak: Int

    var isCompleteToday: Bool { !blockedToday && (checkedOffToday || loggedToday) }
}

/// Index journal snapshots once for all goals. Completion derived from a log
/// follows edits and deletions without creating a second record to synchronise.
struct HabitProgressIndex {
    private let calendar: Calendar
    private let today: Date
    private let yesterday: Date?
    private let rules: [UUID: HabitLogRule]
    private var manualDays: [UUID: Set<Date>] = [:]
    private var journalDays: Set<Date> = []
    private var observationDays: [UUID: Set<Date>] = [:]
    private var continuedDays: [UUID: Set<Date>] = [:]

    // UTC represents civil dates as comparable values, so consecutive days
    // are the same length even when the original time zones had a DST change.
    private static let civilCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()

    init(completions: [HabitCompletion], links: [HabitLogLink], untickIDs: Set<UUID> = [],
         continuations: [HabitLogContinuation] = [], entries: [JournalEntry],
         privacy: SensitiveJournalPolicy, asOf date: Date, calendar: Calendar, includesHistory: Bool = true) {
        self.calendar = calendar
        today = Self.civilDay(for: date, calendar: calendar)
        yesterday = Self.civilCalendar.date(byAdding: .day, value: -1, to: today)
        rules = Dictionary(links.map { ($0.habitID, $0.rule(unticksWhenLogged: untickIDs.contains($0.habitID))) },
                           uniquingKeysWith: { first, _ in first })
        for completion in completions {
            guard let day = Self.civilDay(for: completion.dayKey), day <= today,
                  includesHistory || day == today else { continue }
            manualDays[completion.habitID, default: []].insert(day)
        }

        let countsAnyEntry = rules.values.contains(.anyEntry)
        let linkedIDs = Set(rules.values.compactMap(\.itemIDs).joined())
        guard countsAnyEntry || !linkedIDs.isEmpty else { return }
        let continuedItems = Dictionary(grouping: continuations.filter { continuation in
            rules[continuation.habitID]?.itemIDs?.contains(continuation.replacement.selectedID) == true
        }, by: \.replacement.replacementID)

        for entry in entries {
            var entryCalendar = calendar
            entryCalendar.timeZone = TimeZone(identifier: entry.timeZoneIdentifier) ?? calendar.timeZone
            let day = Self.civilDay(for: entry.occurredAt, calendar: entryCalendar)
            guard day <= today, includesHistory || day == today else { continue }
            let preview = entry.preview
            let content = preview.content
            // Grow and its dashboard summary are visible even with private records locked.
            guard content.hasContent,
                  privacy.allows(content, on: .statistics, readable: preview.isReadable) else { continue }
            if countsAnyEntry { journalDays.insert(day) }
            func collect(_ id: UUID) {
                if linkedIDs.contains(id) { observationDays[id, default: []].insert(day) }
                // Use the entry instant before grouping by day. An earlier
                // log on the day of the merge keeps its original meaning.
                for continuation in continuedItems[id, default: []] where entry.occurredAt >= continuation.replacement.startsAt {
                    continuedDays[continuation.habitID, default: []].insert(day)
                }
            }
            if let mood = content.mood { collect(mood.id) }
            for activity in content.activities { collect(activity.id) }
            for emotion in content.emotions { collect(emotion.id) }
            for measurement in content.measurements { collect(measurement.id) }
        }
    }

    func progress(for habit: Habit) -> HabitProgress {
        let manual = manualDays[habit.id, default: []]
        let rule = rules[habit.id]
        let unticksWhenLogged: Bool = if case .untickWhenLogged = rule { true } else { false }
        var logged: Set<Date> = []
        switch rule {
        case .anyEntry:
            logged = journalDays
        case .observations(let ids), .untickWhenLogged(let ids):
            for id in ids { logged.formUnion(observationDays[id, default: []]) }
        case nil:
            break
        }
        logged.formUnion(continuedDays[habit.id, default: []])
        let firstDay = Self.civilDay(for: habit.createdAt, calendar: calendar)
        logged = logged.filter { $0 >= firstDay }

        // Keep the manual record so correcting a saved entry can restore the check.
        let completedDays = unticksWhenLogged ? manual.subtracting(logged) : manual.union(logged)
        var lastDay: Date?
        var run = 0
        var best = 0
        for day in completedDays.sorted() {
            let previous = Self.civilCalendar.date(byAdding: .day, value: -1, to: day)
            run = lastDay == previous ? run + 1 : 1
            best = max(best, run)
            lastDay = day
        }
        let matchedToday = logged.contains(today)
        let blockedToday = unticksWhenLogged && matchedToday
        // An unfinished day leaves yesterday's streak open. A matching log closes today's goal.
        let continues = lastDay == today || (lastDay != nil && lastDay == yesterday)
        return HabitProgress(hasLogLink: rule != nil, unticksWhenLogged: unticksWhenLogged,
                             checkedOffToday: manual.contains(today), loggedToday: !unticksWhenLogged && matchedToday,
                             blockedToday: blockedToday, currentStreak: !blockedToday && continues ? run : 0, bestStreak: best)
    }

    private static func civilDay(for date: Date, calendar: Calendar) -> Date {
        civilCalendar.date(from: HabitCompletion.civilComponents(for: date, calendar: calendar)) ?? date
    }

    private static func civilDay(for key: String) -> Date? {
        let fields = key.split(separator: ":", omittingEmptySubsequences: false).compactMap { Int($0) }
        guard fields.count == 4 else { return nil }
        return civilCalendar.date(from: DateComponents(era: fields[0], year: fields[1], month: fields[2], day: fields[3]))
    }
}
