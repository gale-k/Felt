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
        try FeltStore.insert(habit, in: context)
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
}
