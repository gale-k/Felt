import Foundation
import SwiftData
import Testing
@testable import Felt

@MainActor
struct HabitProgressTests {
    @Test func currentStreakKeepsYesterdayWhileTodayIsOpenAndBestSurvivesAGap() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/London"))
        let first = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 28, hour: 20)))
        let habit = Habit(name: "Read", createdAt: first)
        let days = try [0, 1, 2, 4, 8].map { offset in
            try #require(calendar.date(byAdding: .day, value: offset, to: first))
        }
        // The run crosses a clock change. A duplicate and a future day cannot widen it.
        let completions = (days + [days[1]]).map { HabitCompletion(habitID: habit.id, day: $0, calendar: calendar) }
        let march30 = HabitProgressIndex(completions: completions, links: [], entries: [],
                                         privacy: .init(), asOf: days[2], calendar: calendar).progress(for: habit)
        #expect(march30.currentStreak == 3 && march30.bestStreak == 3 && march30.isCompleteToday)

        let april2 = try #require(calendar.date(byAdding: .day, value: 1, to: days[3]))
        let open = HabitProgressIndex(completions: completions, links: [], entries: [],
                                      privacy: .init(), asOf: april2, calendar: calendar).progress(for: habit)
        #expect(open.currentStreak == 1 && open.bestStreak == 3 && !open.isCompleteToday)

        let april3 = try #require(calendar.date(byAdding: .day, value: 2, to: days[3]))
        let missed = HabitProgressIndex(completions: completions, links: [], entries: [],
                                        privacy: .init(), asOf: april3, calendar: calendar).progress(for: habit)
        #expect(missed.currentStreak == 0 && missed.bestStreak == 3)
    }

    @Test func linkedSourcesUseRecordedDaysAndFollowJournalEditsAndDeletes() throws {
        let store = try FeltStore.makeContainer(inMemory: true)
        let context = store.mainContext
        let calendar = Calendar(identifier: .gregorian)
        let today = try #require(ISO8601DateFormatter().date(from: "2026-11-29T12:00:00Z"))
        let yesterday = today.addingTimeInterval(-86_400)
        let beforeGoal = yesterday.addingTimeInterval(-86_400)
        let tomorrow = today.addingTimeInterval(86_400)
        let lastNight = try #require(ISO8601DateFormatter().date(from: "2026-11-29T02:00:00Z"))
        let walk = try FeltStore.saveDefinition(.init(kind: .activity, name: "Walk"), in: context)
        let water = try FeltStore.saveDefinition(.init(kind: .measurement, name: "Water"), in: context)
        let habit = Habit(name: "A little wellbeing", createdAt: yesterday)
        try FeltStore.insert(habit, logRule: .observations([walk.id, water.id]), in: context)
        // This entry was still on the previous civil day in the place it was logged.
        let past = try FeltStore.saveEntry(.init(occurredAt: lastNight, timeZoneIdentifier: "America/New_York",
                                                activities: [walk.activityObservation()]), in: context)
        let measurement = try FeltStore.saveEntry(.init(occurredAt: today, timeZoneIdentifier: "UTC",
                                                       measurements: [water.measurementObservation(value: 0)]), in: context)
        let duplicate = try FeltStore.saveEntry(.init(occurredAt: today, timeZoneIdentifier: "UTC",
                                                     activities: [walk.activityObservation()]), in: context)
        for date in [beforeGoal, tomorrow] {
            try FeltStore.saveEntry(.init(occurredAt: date, timeZoneIdentifier: "UTC",
                                          activities: [walk.activityObservation()]), in: context)
        }
        var renamed = walk.content
        renamed.name = "Walking outdoors"
        try FeltStore.saveDefinition(renamed, editing: walk, in: context)

        func progress(asOf date: Date) throws -> HabitProgress {
            var utc = calendar
            utc.timeZone = TimeZone(secondsFromGMT: 0)!
            return try HabitProgressIndex(completions: context.fetch(FetchDescriptor<HabitCompletion>()),
                                          links: context.fetch(FetchDescriptor<HabitLogLink>()),
                                          entries: context.fetch(FetchDescriptor<JournalEntry>()),
                                          privacy: .init(), asOf: date, calendar: utc).progress(for: habit)
        }

        let original = try progress(asOf: today)
        #expect(original.loggedToday && original.currentStreak == 2 && original.bestStreak == 2)
        #expect(try progress(asOf: lastNight).currentStreak == 2)
        try FeltStore.delete(duplicate, in: context)
        #expect(try progress(asOf: today).loggedToday)
        var edited = measurement.content
        edited.measurements = []
        edited.note = "No matching item"
        try FeltStore.saveEntry(edited, replacing: measurement.content, in: context)
        #expect(try !progress(asOf: today).isCompleteToday)
        #expect(try progress(asOf: today).currentStreak == 1)
        try FeltStore.delete(past, in: context)
        #expect(try progress(asOf: today).bestStreak == 0)
    }

    @Test func anyEntryExcludesPrivateRecordsAndUnlinkingPreservesManualHistory() throws {
        let store = try FeltStore.makeContainer(inMemory: true)
        let context = store.mainContext
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let today = try #require(ISO8601DateFormatter().date(from: "2026-11-29T12:00:00Z"))
        let yesterday = today.addingTimeInterval(-86_400)
        let habit = Habit(name: "Journal", createdAt: yesterday)
        try FeltStore.insert(habit, logRule: .anyEntry, in: context)
        try FeltStore.toggleCompletion(for: habit, on: yesterday, in: context, calendar: calendar)
        try FeltStore.saveEntry(.init(occurredAt: today, timeZoneIdentifier: "UTC", note: "Private", isPrivate: true), in: context)

        func progress() throws -> HabitProgress {
            try HabitProgressIndex(completions: context.fetch(FetchDescriptor<HabitCompletion>()),
                                   links: context.fetch(FetchDescriptor<HabitLogLink>()),
                                   entries: context.fetch(FetchDescriptor<JournalEntry>()),
                                   privacy: .init(), asOf: today, calendar: calendar).progress(for: habit)
        }

        #expect(try !progress().isCompleteToday)
        try FeltStore.saveEntry(.init(occurredAt: today, timeZoneIdentifier: "UTC", note: "Public"), in: context)
        #expect(try progress().loggedToday && progress().currentStreak == 2)
        #expect(throws: FeltStoreError.emptyHabitLogRule) {
            try FeltStore.update(habit, name: "Invalid", logRule: .observations([]), in: context)
        }
        #expect(habit.name == "Journal")
        try FeltStore.update(habit, name: "Write", logRule: nil, in: context)
        #expect(habit.name == "Write")
        #expect(try !progress().isCompleteToday && progress().bestStreak == 1)
    }

    @Test func untickRuleSuppressesOnlyMatchingDaysAndRevealsTheOriginalChecksAfterCorrection() throws {
        let store = try FeltStore.makeContainer(inMemory: true)
        let context = store.mainContext
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let today = try #require(ISO8601DateFormatter().date(from: "2026-11-29T12:00:00Z"))
        let yesterday = today.addingTimeInterval(-86_400)
        let first = yesterday.addingTimeInterval(-86_400)
        let activity = try FeltStore.saveDefinition(.init(kind: .activity, name: "Walking"), in: context)
        let observation = activity.activityObservation()
        let habit = Habit(name: "Rest day", createdAt: first)
        try FeltStore.insert(habit, logRule: .untickWhenLogged([activity.id]), in: context)

        func progress(includesHistory: Bool = true) throws -> HabitProgress {
            let markers = try context.fetch(FetchDescriptor<HabitLogUntick>())
            return try HabitProgressIndex(completions: context.fetch(FetchDescriptor<HabitCompletion>()),
                                          links: context.fetch(FetchDescriptor<HabitLogLink>()),
                                          untickIDs: Set(markers.map(\.habitID)),
                                          entries: context.fetch(FetchDescriptor<JournalEntry>()),
                                          privacy: .init(), asOf: today, calendar: calendar,
                                          includesHistory: includesHistory).progress(for: habit)
        }

        #expect(try !progress().isCompleteToday && progress().bestStreak == 0)
        for day in [first, yesterday, today] {
            try FeltStore.toggleCompletion(for: habit, on: day, in: context, calendar: calendar)
        }
        // A matching private entry and an unrelated public entry leave the check in place.
        try FeltStore.saveEntry(.init(occurredAt: today, timeZoneIdentifier: "UTC",
                                      activities: [observation], isPrivate: true), in: context)
        try FeltStore.saveEntry(.init(occurredAt: today, timeZoneIdentifier: "UTC", note: "Unrelated"), in: context)
        #expect(try progress().isCompleteToday && progress().currentStreak == 3)

        try FeltStore.saveEntry(.init(occurredAt: first, timeZoneIdentifier: "UTC",
                                      activities: [observation]), in: context)
        #expect(try progress().currentStreak == 2 && progress().bestStreak == 2)
        let entry = try FeltStore.saveEntry(.init(occurredAt: today, timeZoneIdentifier: "UTC",
                                                activities: [observation]), in: context)
        let duplicate = try FeltStore.saveEntry(.init(occurredAt: today, timeZoneIdentifier: "UTC",
                                                     activities: [observation]), in: context)
        let blocked = try progress()
        #expect(blocked.blockedToday && blocked.checkedOffToday && !blocked.isCompleteToday)
        #expect(blocked.currentStreak == 0 && blocked.bestStreak == 1)
        #expect(try !progress(includesHistory: false).isCompleteToday)

        // Any remaining matching entry still suppresses the day.
        var edited = entry.content
        edited.activities = []
        edited.note = "Corrected"
        try FeltStore.saveEntry(edited, replacing: entry.content, in: context)
        #expect(try progress().blockedToday)
        try FeltStore.delete(duplicate, in: context)
        #expect(try progress().isCompleteToday && progress().currentStreak == 2)
        #expect(try context.fetchCount(FetchDescriptor<HabitCompletion>()) == 3)
    }

    @Test func itemMergesContinueGoalLinksForwardWithoutRecountingEarlierEntries() throws {
        let store = try FeltStore.makeContainer(inMemory: true)
        let context = store.mainContext
        try FeltStore.seedDefinitions(in: context)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        let day = calendar.startOfDay(for: .now)
        let firstMerge = day.addingTimeInterval(3_600)
        let secondMerge = day.addingTimeInterval(7_200)
        let asOf = day.addingTimeInterval(10_800)
        let original = try FeltStore.saveDefinition(.init(kind: .activity, name: "Original"), in: context)
        let intermediate = try FeltStore.saveDefinition(.init(kind: .activity, name: "Intermediate"), in: context)
        let retained = try FeltStore.saveDefinition(.init(kind: .activity, name: "Retained"), in: context)
        let positive = Habit(name: "Complete on log", createdAt: day)
        let negative = Habit(name: "Untick on log", createdAt: day)
        try FeltStore.insert(positive, logRule: .observations([original.id]), in: context)
        try FeltStore.insert(negative, logRule: .untickWhenLogged([original.id]), in: context)
        try FeltStore.toggleCompletion(for: negative, on: day, in: context, calendar: calendar)

        func log(_ item: TrackingDefinition, at date: Date) throws -> JournalEntry {
            try FeltStore.saveEntry(.init(occurredAt: date, timeZoneIdentifier: "UTC", activities: [item.activityObservation()]), in: context)
        }
        func progress() throws -> HabitProgressIndex {
            try HabitProgressIndex(completions: context.fetch(FetchDescriptor<HabitCompletion>()),
                                   links: context.fetch(FetchDescriptor<HabitLogLink>()),
                                   untickIDs: Set(context.fetch(FetchDescriptor<HabitLogUntick>()).map(\.habitID)),
                                   continuations: context.fetch(FetchDescriptor<HabitLogContinuation>()),
                                   entries: context.fetch(FetchDescriptor<JournalEntry>()),
                                   privacy: .init(), asOf: asOf, calendar: calendar)
        }

        _ = try log(intermediate, at: firstMerge.addingTimeInterval(-1))
        try FeltStore.mergeForFutureLogging(original, into: intermediate, at: firstMerge, in: context)
        #expect(try !progress().progress(for: positive).isCompleteToday)
        #expect(try progress().progress(for: negative).isCompleteToday)

        let newer = try log(intermediate, at: firstMerge.addingTimeInterval(1))
        #expect(try progress().progress(for: positive).isCompleteToday)
        #expect(try progress().progress(for: negative).blockedToday)

        _ = try log(retained, at: secondMerge.addingTimeInterval(-1))
        try FeltStore.mergeForFutureLogging(intermediate, into: retained, at: secondMerge, in: context)
        #expect(try progress().progress(for: positive).isCompleteToday)
        try FeltStore.delete(newer, in: context)
        #expect(try !progress().progress(for: positive).isCompleteToday)
        _ = try log(retained, at: secondMerge.addingTimeInterval(1))
        #expect(try progress().progress(for: positive).currentStreak == 1)
        #expect(try progress().progress(for: negative).blockedToday)

        // The backup and cloud habit payloads preserve both dated continuations.
        let backup = try FeltStore.makeBackup(in: context)
        let expected = try #require(backup.habits.first { $0.id == negative.id }?.continuations)
        #expect(Set(expected.map(\.startsAt)) == [firstMerge, secondMerge])
        let restored = try FeltStore.makeContainer(inMemory: true)
        try FeltStore.seedDefinitions(in: restored.mainContext)
        _ = try FeltStore.restoreBackup(backup, in: restored.mainContext)
        #expect(try FeltStore.makeBackup(in: restored.mainContext).habits.first { $0.id == negative.id }?.continuations == expected)
        let wireName = FeltCloudRecord.key("habit", negative.id)
        let wire = try #require(FeltCloudRecord.snapshots(backup)[wireName])
        let receiving = try FeltStore.makeContainer(inMemory: true)
        try FeltStore.applyCloudChanges([.init(name: wireName, before: nil, record: wire.record)], in: receiving.mainContext)
        #expect(try FeltStore.makeBackup(in: receiving.mainContext).habits.first?.continuations == expected)

        try FeltStore.update(positive, name: positive.name, logRule: nil, in: context)
        #expect(try !progress().progress(for: positive).isCompleteToday)
        #expect(try context.fetchCount(FetchDescriptor<HabitLogContinuation>()) == expected.count)
    }

    @Test func migratesAnExistingGoalAndItsChecksFromV5() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "journal.store")
        let now = Date.now
        let id = try writeLegacyHabit(at: url, date: now)
        let updated = try FeltStore.makeContainer(storeURL: url)
        let context = updated.mainContext
        let habit = try #require(context.fetch(FetchDescriptor<Habit>()).first)
        #expect(habit.id == id)
        #expect(try context.fetchCount(FetchDescriptor<HabitLogLink>()) == 0)
        let index = try HabitProgressIndex(completions: context.fetch(FetchDescriptor<HabitCompletion>()),
                                           links: [], entries: [], privacy: .init(), asOf: now, calendar: .current)
        #expect(index.progress(for: habit).checkedOffToday && index.progress(for: habit).currentStreak == 1)
    }

    @Test func migratesAnExistingPositiveLinkFromV6() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "journal.store")
        let activityID = UUID()
        let habitID = try writeV6Link(at: url, activityID: activityID)
        let updated = try FeltStore.makeContainer(storeURL: url)
        let context = updated.mainContext
        let link = try #require(context.fetch(FetchDescriptor<HabitLogLink>()).first)
        #expect(link.habitID == habitID && link.rule == .observations([activityID]))
        #expect(try context.fetchCount(FetchDescriptor<HabitLogUntick>()) == 0)
    }

    // Close the original writers before opening the migrated store.
    private func writeLegacyHabit(at url: URL, date: Date) throws -> UUID {
        let schema = Schema(versionedSchema: FeltSchemaV5.self)
        let config = ModelConfiguration("Felt", schema: schema, url: url, cloudKitDatabase: .none)
        let original = try ModelContainer(for: schema, configurations: [config])
        let habit = Habit(name: "Existing daily habit", createdAt: date)
        try FeltStore.insert(habit, in: original.mainContext)
        try FeltStore.toggleCompletion(for: habit, on: date, in: original.mainContext)
        return habit.id
    }

    private func writeV6Link(at url: URL, activityID: UUID) throws -> UUID {
        let schema = Schema(versionedSchema: FeltSchemaV6.self)
        let config = ModelConfiguration("Felt", schema: schema, url: url, cloudKitDatabase: .none)
        let original = try ModelContainer(for: schema, configurations: [config])
        let habit = Habit(name: "Existing linked goal")
        original.mainContext.insert(habit)
        original.mainContext.insert(HabitLogLink(habitID: habit.id, rule: .observations([activityID])))
        try original.mainContext.save()
        return habit.id
    }
}
