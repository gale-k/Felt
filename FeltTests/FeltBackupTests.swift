import Foundation
import SwiftData
import Testing
@testable import Felt

@MainActor
struct FeltBackupTests {
    @Test func backupRestoresPrivateEntriesAttachmentsHabitsAndTheStarterLibrary() throws {
        let source = try seededStore()
        let context = source.mainContext
        let created = Date(timeIntervalSince1970: 1_700_000_000)
        let habit = Habit(name: "Read a page", symbol: "book", createdAt: created)
        try FeltStore.insert(habit, logRule: .anyEntry, in: context)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Pacific/Auckland"))
        try FeltStore.toggleCompletion(for: habit, on: created, in: context, calendar: calendar)
        try FeltStore.setArchived(true, for: habit, in: context)
        try FeltStore.saveWritingTemplate(name: "Weekly", text: "What helped?", editing: nil, in: context)
        let preferences = try #require(context.fetch(FetchDescriptor<TrackingPreferences>()).first)
        try FeltStore.saveSelectionConfiguration(.init(style: .circles), for: .activity, preferences: preferences, in: context)

        let attachment = JournalAttachment(fileName: "note.txt", type: "public.plain-text", data: Data("attachment".utf8))
        let entry = try FeltStore.saveEntry(.init(occurredAt: created, note: "A private journal entry",
                                                 attachments: [attachment], isPrivate: true), in: context)
        let group = try #require(StarterTrackingCatalogue.bundled.groups.first { $0.key == "sleep" })
        let nap = try #require(StarterTrackingCatalogue.itemsByKey["activity.naps"])
        try FeltStore.enableCatalogueGroup(group, itemIDs: [], disabling: [nap.id], in: context)

        let archive = try FeltStore.makeBackup(in: context)
        let file = try FeltBackupFile(backup: archive, password: "archive fixture")
        let data = try JSONEncoder().encode(file)
        #expect(!String(decoding: data, as: UTF8.self).contains(entry.note))
        let opened = try FeltBackupFile.decode(data)
        #expect(opened.needsPassword)
        #expect(throws: FeltBackupError.self) { try opened.open(password: "wrong password") }

        let target = try seededStore()
        let restored = try FeltStore.restoreBackup(opened.open(password: "archive fixture"), in: target.mainContext)
        #expect(restored.entries == 1 && restored.habits == 1 && restored.completions == 1 && restored.restoredLibrary)
        let result = try FeltStore.makeBackup(in: target.mainContext)
        #expect(result.entries.first?.content == entry.content)
        #expect(result.entries.first?.createdAt == entry.createdAt)
        #expect(result.entries.first?.modifiedAt == entry.modifiedAt)
        #expect(result.completions.first?.dayKey == HabitCompletion.dayKey(for: created, calendar: calendar))
        #expect(result.habits.first?.id == habit.id && result.habits.first?.isArchived == true)
        #expect(result.habits.first?.logRule == .anyEntry)
        #expect(result.library == archive.library)
    }

    @Test func mergeKeepsLocalEditsAndDoesNotDuplicateExistingEntries() throws {
        let source = try seededStore()
        let original = try FeltStore.saveEntry(.init(note: "Earlier edit"), in: source.mainContext)
        let missing = try FeltStore.saveEntry(.init(note: "Missing entry"), in: source.mainContext)
        let archive = try FeltStore.makeBackup(in: source.mainContext)
        let file = try FeltBackupFile(backup: archive, password: nil)
        let target = try seededStore()

        let local = try FeltStore.saveEntry(.init(entryID: original.id, note: "Current edit"), in: target.mainContext)
        try FeltStore.saveWritingTemplate(name: "Local template", text: "Current settings", editing: nil, in: target.mainContext)
        let first = try FeltStore.restoreBackup(file.open(password: nil), in: target.mainContext)
        let second = try FeltStore.restoreBackup(file.open(password: nil), in: target.mainContext)
        #expect(first.entries == 1 && !first.restoredLibrary && second.entries == 0)
        #expect(local.note == "Current edit")
        let snapshot = try FeltStore.makeBackup(in: target.mainContext)
        #expect(Set(snapshot.entries.map(\.content.entryID)) == [original.id, missing.id])
        #expect(snapshot.library.templates.first?.name == "Local template")
    }

    @Test func backupRestoresAnUntickRuleAndItsManualCheck() throws {
        let source = try seededStore()
        let activity = try FeltStore.saveDefinition(.init(kind: .activity, name: "Fixture activity"), in: source.mainContext)
        let created = Date(timeIntervalSince1970: 1_700_000_000)
        let habit = Habit(name: "Avoid an activity", createdAt: created)
        try FeltStore.insert(habit, logRule: .untickWhenLogged([activity.id]), in: source.mainContext)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        try FeltStore.toggleCompletion(for: habit, on: created, in: source.mainContext, calendar: calendar)
        try FeltStore.saveEntry(.init(occurredAt: created, timeZoneIdentifier: "UTC",
                                     activities: [activity.activityObservation()]), in: source.mainContext)

        let backup = try FeltStore.makeBackup(in: source.mainContext)
        let file = try FeltBackupFile(backup: backup, password: nil)
        let bytes = try JSONEncoder().encode(file)
        let decoded = try FeltBackupFile.decode(bytes).open(password: nil)
        let target = try seededStore()
        let result = try FeltStore.restoreBackup(decoded, in: target.mainContext)
        #expect(result.habits == 1 && result.completions == 1 && result.entries == 1 && result.restoredLibrary)
        #expect(result.goalsWithUnavailableLogItems.isEmpty)

        // Keep the manual record so corrections to the activity log can reveal it again.
        let restored = try FeltStore.makeBackup(in: target.mainContext)
        let restoredHabit = try #require(restored.habits.first)
        #expect(restoredHabit.id == habit.id)
        #expect(restoredHabit.logRule == nil)
        #expect(restoredHabit.untickLogItemIDs == [activity.id])
        #expect(restored.completions.first?.habitID == habit.id)
        #expect(restored.entries.first?.content.activities.map(\.id) == [activity.id])
    }

    @Test func mergeRecoversRequiredGoalItemsAndPreservesExistingContinuations() throws {
        let source = try seededStore()
        let context = source.mainContext
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let later = start.addingTimeInterval(86_400)
        let calendar = try utcCalendar()
        let current = try FeltStore.saveDefinition(.init(kind: .activity, name: "Instrument practice", group: "Music"), in: context)
        let earlier = try FeltStore.saveDefinition(.init(kind: .activity, name: "Piano practice"), in: context)
        let unrelated = try FeltStore.saveDefinition(.init(kind: .activity, name: "Record rehearsal"), in: context)
        let positive = Habit(name: "Practise", createdAt: start)
        let negative = Habit(name: "Day off practice", createdAt: start)
        try FeltStore.insert(positive, logRule: .observations([current.id]), in: context)
        try FeltStore.insert(negative, logRule: .untickWhenLogged([earlier.id]), in: context)
        try FeltStore.toggleCompletion(for: negative, on: later, in: context, calendar: calendar)
        try FeltStore.mergeForFutureLogging(earlier, into: current, at: start, in: context)
        let backup = try FeltStore.makeBackup(in: context)

        let destination = try seededStore()
        let local = destination.mainContext
        try FeltStore.saveEntry(.init(note: "Established journal"), in: local)
        let result = try FeltStore.restoreBackup(backup, in: local)
        #expect(!result.restoredLibrary && result.restoredLogItems == 1)
        #expect(result.goalsWithUnavailableLogItems.isEmpty)
        let definitions = try local.fetch(FetchDescriptor<TrackingDefinition>())
        #expect(!definitions.contains { [earlier.id, unrelated.id].contains($0.id) })
        let recovered = try #require(definitions.first { $0.id == current.id })
        #expect(recovered.group.isEmpty)
        let intents = try local.fetch(FetchDescriptor<FeltCloudRestoreIntent>())
        #expect(intents.contains { $0.recordName == FeltCloudRecord.key("definition", current.id) })
        let resumed = try local.fetch(FetchDescriptor<Habit>())
        let restoredPositive = try #require(resumed.first { $0.id == positive.id })
        let restoredNegative = try #require(resumed.first { $0.id == negative.id })
        #expect(try progress(in: local, asOf: later).progress(for: restoredNegative).isCompleteToday)
        try FeltStore.saveEntry(.init(occurredAt: later, timeZoneIdentifier: "UTC", activities: [recovered.activityObservation()]), in: local)
        let afterLog = try progress(in: local, asOf: later)
        #expect(afterLog.progress(for: restoredPositive).isCompleteToday)
        #expect(afterLog.progress(for: restoredNegative).blockedToday)
        #expect(try FeltStore.makeBackup(in: local).habits.first { $0.id == negative.id }?.continuations ==
                backup.habits.first { $0.id == negative.id }?.continuations)
        let repeated = try FeltStore.restoreBackup(backup, in: local)
        #expect(repeated.habits == 0 && repeated.restoredLogItems == 0)
    }

    @Test func mergeReportsAmbiguousLinksAndAnExplicitReplacementStartsAtItsSave() throws {
        let source = try seededStore()
        let original = try FeltStore.saveDefinition(.init(kind: .activity, name: "Indoor rowing"), in: source.mainContext)
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let cutoff = start.addingTimeInterval(86_400)
        let calendar = try utcCalendar()
        let positive = Habit(name: "Row today", createdAt: start)
        let negative = Habit(name: "Rest today", createdAt: start)
        try FeltStore.insert(positive, logRule: .observations([original.id]), in: source.mainContext)
        try FeltStore.insert(negative, logRule: .untickWhenLogged([original.id]), in: source.mainContext)
        try FeltStore.toggleCompletion(for: negative, on: start, in: source.mainContext, calendar: calendar)
        try FeltStore.toggleCompletion(for: negative, on: cutoff, in: source.mainContext, calendar: calendar)
        try FeltStore.saveEntry(.init(occurredAt: start, timeZoneIdentifier: "UTC", activities: [original.activityObservation()]),
                                in: source.mainContext)

        let destination = try seededStore()
        let local = destination.mainContext
        let existing = try FeltStore.saveDefinition(.init(kind: .activity, name: original.name), in: local)
        let backup = try FeltStore.makeBackup(in: source.mainContext)
        let restored = try FeltStore.restoreBackup(backup, in: local)
        #expect(!restored.restoredLibrary && restored.restoredLogItems == 0)
        #expect(Set(restored.goalsWithUnavailableLogItems.map(\.name)) == [positive.name, negative.name])
        #expect(restored.goalsWithUnavailableLogItems.allSatisfy { $0.knownPublicItemNames == [original.name] })
        let definitions = try local.fetch(FetchDescriptor<TrackingDefinition>())
        #expect(definitions.filter { $0.name == original.name }.map(\.id) == [existing.id])
        let imported = try FeltStore.makeBackup(in: local)
        #expect(imported.habits.first { $0.id == positive.id }?.resolvedLogRule == .observations([original.id]))
        #expect(imported.habits.first { $0.id == negative.id }?.resolvedLogRule == .untickWhenLogged([original.id]))
        #expect(imported.habits.allSatisfy { $0.continuations == nil })
        let goals = try local.fetch(FetchDescriptor<Habit>())
        let restoredPositive = try #require(goals.first { $0.id == positive.id })
        let restoredNegative = try #require(goals.first { $0.id == negative.id })

        let replacement = HabitLogReplacement(selectedID: original.id, replacementID: existing.id, startsAt: cutoff)
        try FeltStore.update(restoredPositive, name: positive.name, logRule: .observations([original.id]), continuations: [replacement], in: local)
        try FeltStore.update(restoredNegative, name: negative.name, logRule: .untickWhenLogged([original.id]), continuations: [replacement], in: local)
        let history = try progress(in: local, asOf: start)
        #expect(history.progress(for: restoredPositive).loggedToday)
        #expect(history.progress(for: restoredNegative).blockedToday)

        // A same-name log from the destination on the day of the repair only counts after its instant.
        let before = cutoff.addingTimeInterval(-1)
        try FeltStore.saveEntry(.init(occurredAt: before, timeZoneIdentifier: "UTC", activities: [existing.activityObservation()]), in: local)
        let beforeMatch = try progress(in: local, asOf: cutoff)
        #expect(!beforeMatch.progress(for: restoredPositive).loggedToday)
        #expect(beforeMatch.progress(for: restoredNegative).isCompleteToday)
        try FeltStore.saveEntry(.init(occurredAt: cutoff, timeZoneIdentifier: "UTC", activities: [existing.activityObservation()]), in: local)
        let afterMatch = try progress(in: local, asOf: cutoff)
        #expect(afterMatch.progress(for: restoredPositive).loggedToday)
        #expect(afterMatch.progress(for: restoredNegative).blockedToday)
    }

    @Test func mergeLeavesPrivateGoalDefinitionsInTheirOriginalLibrary() throws {
        let source = try seededStore()
        let context = source.mainContext
        try FeltStore.saveGroup(.init(name: "Personal group"), kind: .activity, in: context)
        let definitions = try context.fetch(FetchDescriptor<TrackingGroup>())
        let group = try #require(definitions.first { $0.name == "Personal group" })
        let item = try FeltStore.saveDefinition(.init(kind: .activity, name: "Personal activity", group: group.name), in: context)
        let goal = Habit(name: "Earlier public goal")
        try FeltStore.insert(goal, logRule: .observations([item.id]), in: context)
        try FeltStore.saveGroup(group.content, kind: group.kind, editing: group,
                                privacy: .init(sensitive: true, concealed: true), in: context)

        let destination = try seededStore()
        let local = destination.mainContext
        try FeltStore.saveEntry(.init(note: "Established journal"), in: local)
        let result = try FeltStore.restoreBackup(FeltStore.makeBackup(in: context), in: local)
        #expect(result.restoredLogItems == 0 && result.goalsWithUnavailableLogItems.map(\.name) == [goal.name])
        #expect(result.goalsWithUnavailableLogItems.first?.knownPublicItemNames.isEmpty == true)
        let localDefinitions = try local.fetch(FetchDescriptor<TrackingDefinition>())
        #expect(!localDefinitions.contains { $0.id == item.id })
        let restored = try FeltStore.makeBackup(in: local)
        #expect(restored.habits.first?.resolvedLogRule == .observations([item.id]))
    }

    @Test func restoredRecordsKeepExplicitRecoveryIntentAcrossReopen() throws {
        let source = try seededStore()
        let entry = try FeltStore.saveEntry(.init(note: "Recovered journal note"), in: source.mainContext)
        let habit = Habit(name: "Walk")
        try FeltStore.insert(habit, in: source.mainContext)
        try FeltStore.toggleCompletion(for: habit, on: .now, in: source.mainContext)
        let archive = try FeltStore.makeBackup(in: source.mainContext)
        let completion = try #require(archive.completions.first)
        let name = FeltCloudRecord.key("entry", entry.id)
        let expected = Set([name, FeltCloudRecord.key("habit", habit.id),
                            FeltCloudRecord.key("completion", habit.id, completion.dayKey)])
        let previous = try #require(FeltCloudRecord.snapshots(archive)[name])
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "journal.store")

        do {
            let destination = try FeltStore.makeContainer(storeURL: url)
            let context = destination.mainContext
            try FeltStore.seedDefinitions(in: context)
            _ = try FeltStore.restoreBackup(archive, in: context)
            _ = try FeltStore.restoreBackup(archive, in: context)
            let intents = try context.fetch(FetchDescriptor<FeltCloudRestoreIntent>())
            #expect(Set(intents.map(\.recordName)) == expected && intents.count == expected.count)
            let intent = try #require(intents.first { $0.recordName == name })
            #expect(FeltCloudChange.direction(local: previous.digest, localDate: previous.record.editedAt,
                                             remote: FeltCloudChange.deleted, remoteDate: nil,
                                             common: nil, starter: nil) == .download)
            #expect(intent.direction(againstDeletionTag: "old-deletion") == .upload)
            try FeltStore.commit(in: context, notifiesObservers: false) {
                intent.beginReconciliation(deletionTag: "old-deletion")
            }
        }

        let reopened = try FeltStore.makeContainer(storeURL: url)
        let intents = try reopened.mainContext.fetch(FetchDescriptor<FeltCloudRestoreIntent>())
        let reopenedIntent = try #require(intents.first { $0.recordName == name })
        #expect(reopenedIntent.direction(againstDeletionTag: "old-deletion") == .upload)
        #expect(reopenedIntent.direction(againstDeletionTag: "new-deletion") == .download)
        let restored = try FeltStore.makeBackup(in: reopened.mainContext)
        let wireRecords = try FeltCloudRecord.snapshots(restored)
        #expect(wireRecords[name]?.digest == previous.digest)
        #expect(wireRecords.keys.sorted() == (try FeltCloudRecord.snapshots(archive)).keys.sorted())
    }

    @Test func invalidBackupLeavesTheStoreIntact() throws {
        let store = try seededStore()
        let entry = try FeltStore.saveEntry(.init(note: "Local journal"), in: store.mainContext)
        let archive = try FeltStore.makeBackup(in: store.mainContext)
        let duplicate = FeltBackup(createdAt: .now, entries: archive.entries + archive.entries,
                                   habits: [], completions: [], library: archive.library)
        #expect(throws: FeltBackupError.self) { try FeltStore.restoreBackup(duplicate, in: store.mainContext) }
        #expect(try store.mainContext.fetchCount(FetchDescriptor<JournalEntry>()) == 1)
        #expect(entry.note == "Local journal")
        #expect(throws: FeltBackupError.self) { try FeltBackupFile.decode(Data("{}".utf8)) }
    }

    private func seededStore() throws -> ModelContainer {
        let store = try FeltStore.makeContainer(inMemory: true)
        try FeltStore.seedDefinitions(in: store.mainContext)
        return store
    }

    private func utcCalendar() throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        return calendar
    }

    private func progress(in context: ModelContext, asOf date: Date) throws -> HabitProgressIndex {
        try HabitProgressIndex(completions: context.fetch(FetchDescriptor<HabitCompletion>()),
                               links: context.fetch(FetchDescriptor<HabitLogLink>()),
                               untickIDs: Set(context.fetch(FetchDescriptor<HabitLogUntick>()).map(\.habitID)),
                               continuations: context.fetch(FetchDescriptor<HabitLogContinuation>()),
                               entries: context.fetch(FetchDescriptor<JournalEntry>()), privacy: .init(),
                               asOf: date, calendar: utcCalendar())
    }
}
