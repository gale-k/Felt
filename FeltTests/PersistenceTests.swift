import Foundation
import SwiftData
import Testing
@testable import Felt

@MainActor
struct PersistenceTests {
    @Test func createsEditsAndDeletesSeveralEntriesOnTheSameHistoricalDay() throws {
        let container = try FeltStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let past = Date(timeIntervalSince1970: 1_600_000_000)
        let first = try FeltStore.saveEntry(EntryContent(
            occurredAt: past, timeZoneIdentifier: "Europe/London", note: "First"
        ), in: context)
        let second = try FeltStore.saveEntry(EntryContent(occurredAt: past, note: "Second"), in: context)
        #expect(first.id != second.id)

        var edited = first.content
        edited.note = "Revised"
        edited.isPinned = true
        let updated = try FeltStore.saveEntry(edited, replacing: first.content, in: context)
        #expect(updated.id == first.id)
        #expect(updated.occurredAt == past)
        #expect(updated.timeZoneIdentifier == "Europe/London")
        #expect(updated.note == "Revised")
        #expect(updated.isPinned)

        try FeltStore.delete(second, in: context)
        let saved = try context.fetch(FetchDescriptor<JournalEntry>())
        #expect(saved.map(\.id) == [first.id])
    }

    @Test func reopeningStorePreservesHistoricalSnapshotsAndDefinitionEdits() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "journal.store")
        let entryID = try writeHistoricalFixture(to: url)

        let container = try FeltStore.makeContainer(storeURL: url)
        let context = container.mainContext
        let entry = try #require(context.fetch(FetchDescriptor<JournalEntry>()).first)
        #expect(entry.id == entryID)
        #expect(entry.historyIsReadable)
        #expect(entry.mood?.name == "Original mood")
        #expect(entry.mood?.score == MoodCategory.good.score)
        let measurement = try #require(entry.measurements.first)
        #expect(measurement.value == 0)
        #expect(measurement.unit == "mL")
        #expect(measurement.configuration.max == 500)

        let definitions = try context.fetch(FetchDescriptor<TrackingDefinition>())
        #expect(definitions.contains { $0.name == "Revised mood" && $0.isArchived && $0.category == .bad })
        #expect(definitions.contains { $0.kind == .measurement && $0.measurement.unit == "L" })
    }

    @Test func journalPreviewKeepsClassificationAndAttachmentPresenceWithoutMaterializingMedia() throws {
        let container = try FeltStore.makeContainer(inMemory: true)
        let attachment = JournalAttachment(fileName: "sample.txt", type: "public.plain-text", data: Data([0xfb, 0xff]))
        let entry = try FeltStore.saveEntry(.init(attachments: [attachment]), in: container.mainContext)
        let publicPreview = entry.preview
        #expect(publicPreview.isReadable && publicPreview.content.hasContent)
        #expect(publicPreview.content.attachments?.first?.id == attachment.id)
        #expect(publicPreview.content.attachments?.first?.data.isEmpty == true)
        #expect(entry.content.attachments == [attachment])

        // Changing privacy alone preserves editedAt and must still update the preview.
        let editedAt = entry.modifiedAt
        try entry.sealAsPrivate()
        #expect(entry.modifiedAt == editedAt && entry.preview.content.isPrivate == true)
        let policy = SensitiveJournalPolicy()
        #expect(!policy.allows(entry.preview.content, on: .journal, readable: entry.preview.isReadable))
        #expect(!policy.allows(entry.preview.content, on: .sharedReport, readable: entry.preview.isReadable))
    }

    @Test func draftRetryIsIdempotentAndAnOlderCopyCannotOverwriteACommittedEdit() throws {
        let container = try FeltStore.makeContainer(inMemory: true)
        let context = container.mainContext
        var draft = EntryContent(note: "Some thoughts")
        let first = try FeltStore.saveEntry(draft, in: context)
        let committedAt = first.modifiedAt
        let retried = try FeltStore.saveEntry(draft, in: context)
        #expect(retried.id == first.id && retried.modifiedAt == committedAt)

        var edit = draft
        edit.note = "An edit made elsewhere"
        edit.isPrivate = true
        try FeltStore.saveEntry(edit, replacing: draft, in: context)
        draft.note = "A stale copy with new text"
        #expect(throws: FeltStoreError.entryChanged) { try FeltStore.saveEntry(draft, in: context) }
        let saved = try context.fetch(FetchDescriptor<JournalEntry>())
        #expect(saved.map(\.id) == [draft.entryID])
        #expect(saved.first?.note == edit.note)

        // An explicit separate save preserves both notes and the stricter privacy classification.
        let copy = try FeltStore.saveConflictingDraftAsSeparateEntry(draft, in: context, privacy: .init())
        #expect(copy.id != draft.entryID && copy.note == draft.note && copy.content.isPrivate == true)
        #expect(first.note == edit.note)
    }

    @Test func draftCanBeRestoredReplacedAndRemovedFromDisk() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let url = directory.appending(path: "draft.json")
        let firstEditor = UUID()
        let secondEditor = UUID()
        defer {
            FeltStore.releaseDraft(for: firstEditor)
            FeltStore.releaseDraft(for: secondEditor)
            try? FileManager.default.removeItem(at: directory)
        }

        #expect(try FeltStore.loadDraft(at: url) == nil)
        var draft = EntryContent(note: "An unfinished thought")
        try FeltStore.saveDraft(draft, entryID: draft.entryID, editorID: firstEditor, at: url)
        #expect(try FeltStore.loadDraft(at: url) == draft)

        draft.note = "The thought continued"
        try FeltStore.saveDraft(draft, entryID: draft.entryID, editorID: firstEditor, at: url)
        #expect(try FeltStore.loadDraft(at: url) == draft)
        let competingDraft = EntryContent(note: "From a different window")
        #expect(throws: FeltStoreError.draftOccupied) {
            try FeltStore.saveDraft(competingDraft, entryID: competingDraft.entryID, editorID: secondEditor, at: url)
        }
        #expect(throws: FeltStoreError.draftOccupied) {
            try FeltStore.claimDraft(entryID: draft.entryID, for: secondEditor, at: url)
        }
        try FeltStore.saveDraft(nil, entryID: draft.entryID, editorID: secondEditor, at: url)
        #expect(try FeltStore.loadDraft(at: url) == draft)

        // Reopening after the first editor closes recovers its latest version.
        FeltStore.releaseDraft(for: firstEditor)
        #expect(throws: FeltStoreError.draftOccupied) {
            try FeltStore.saveDraft(draft, entryID: draft.entryID, editorID: firstEditor, at: url)
        }
        let resumed = try FeltStore.claimDraft(entryID: draft.entryID, for: secondEditor, at: url)
        #expect(resumed == draft)
        try FeltStore.saveDraft(nil, entryID: draft.entryID, editorID: secondEditor, at: url)
        try FeltStore.saveDraft(nil, entryID: draft.entryID, editorID: secondEditor, at: url)
        #expect(try FeltStore.loadDraft(at: url) == nil)
        #expect(throws: FeltStoreError.draftChanged) {
            try FeltStore.claimDraft(entryID: draft.entryID, for: secondEditor, at: url)
        }
    }

    @Test func seedingAgainPreservesEditableAndArchivedDefaults() throws {
        let container = try FeltStore.makeContainer(inMemory: true)
        let context = container.mainContext
        try FeltStore.seedDefinitions(in: context)
        let descriptor = FetchDescriptor<TrackingDefinition>()
        let originals = try context.fetch(descriptor)
        #expect(originals.filter { $0.kind == .mood }.count == 5)
        #expect(originals.filter { $0.kind == .emotion }.count >= 66)
        #expect(originals.filter { $0.kind == .measurement }.count >= 14)
        let starter = try #require(originals.first { $0.kind == .mood && $0.category == .rad })
        var renamed = starter.content
        renamed.name = "Accomplished"
        renamed.isArchived = true
        try FeltStore.saveDefinition(renamed, editing: starter, in: context)

        try FeltStore.seedDefinitions(in: context)
        let reseeded = try context.fetch(descriptor)
        #expect(Set(reseeded.map(\.id)) == Set(originals.map(\.id)))
        #expect(reseeded.count == originals.count)
        #expect(reseeded.first { $0.id == starter.id }?.name == "Accomplished")
        #expect(reseeded.first { $0.id == starter.id }?.isArchived == true)
        #expect(try context.fetchCount(FetchDescriptor<JournalEntry>()) == 0)
    }

    @Test func measurementStepperClampingHonoursEachOptionalBound() {
        let lowerOnly = MeasurementConfiguration(min: 0)
        #expect(lowerOnly.clamped(-1) == 0 && lowerOnly.clamped(4) == 4)
        let upperOnly = MeasurementConfiguration(max: 10)
        #expect(upperOnly.clamped(11) == 10 && upperOnly.clamped(-4) == -4)
        let both = MeasurementConfiguration(min: 0, max: 10)
        #expect(both.clamped(-1) == 0 && both.clamped(11) == 10 && both.clamped(4) == 4)
        #expect(MeasurementConfiguration().clamped(-4) == -4)
    }

    @Test func rejectsOutOfRangeObservationsAndRetainsNilForUntrackedMeasurements() throws {
        let container = try FeltStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let definition = try FeltStore.saveDefinition(
            DefinitionContent(kind: .measurement, name: "Energy", measurement: .init(min: 0, max: 10)), in: context
        )
        let valid = try FeltStore.saveEntry(EntryContent(
            measurements: [definition.measurementObservation(value: 0)]
        ), in: context)
        let missing = try FeltStore.saveEntry(EntryContent(note: "No measurement"), in: context)
        #expect(valid.measurements.first?.value == 0)
        #expect(missing.measurements.isEmpty)

        #expect(throws: FeltStoreError.invalidMeasurement) {
            try FeltStore.saveEntry(EntryContent(
                measurements: [definition.measurementObservation(value: 11)]
            ), in: context)
        }
        #expect(try context.fetchCount(FetchDescriptor<JournalEntry>()) == 2)
    }

    @Test func dailyHabitHandlesDaylightSavingAndRoundTripToggle() throws {
        let container = try FeltStore.makeContainer(inMemory: true)
        let context = container.mainContext
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/London"))
        let day = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 29, hour: 0)))
        let evening = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 29, hour: 23)))
        let yesterday = try #require(calendar.date(byAdding: .day, value: -1, to: day))
        let habit = Habit(name: "Read", createdAt: day)
        try FeltStore.insert(habit, in: context)

        #expect(throws: FeltStoreError.unscheduledDay) {
            try FeltStore.toggleCompletion(for: habit, on: yesterday, in: context, calendar: calendar)
        }
        try FeltStore.toggleCompletion(for: habit, on: day, in: context, calendar: calendar)
        let completions = try context.fetch(FetchDescriptor<HabitCompletion>())
        #expect(completions.count == 1)
        #expect(habit.isComplete(on: evening, completions: completions, calendar: calendar))
        try FeltStore.toggleCompletion(for: habit, on: evening, in: context, calendar: calendar)
        #expect(try context.fetchCount(FetchDescriptor<HabitCompletion>()) == 0)
    }

    // Close the writer before reopening the same on-disk store to exercise the
    // versioned schema and snapshot encoding beyond in-memory model state.
    private func writeHistoricalFixture(to url: URL) throws -> UUID {
        let container = try FeltStore.makeContainer(storeURL: url)
        let context = container.mainContext
        let mood = try FeltStore.saveDefinition(
            DefinitionContent(kind: .mood, name: "Original mood", category: .good), in: context
        )
        let measure = try FeltStore.saveDefinition(
            DefinitionContent(kind: .measurement, name: "Water", measurement: .init(min: 0, max: 500, unit: "mL")),
            in: context
        )
        let entry = try FeltStore.saveEntry(EntryContent(
            mood: mood.moodSnapshot(), measurements: [measure.measurementObservation(value: 0)]
        ), in: context)

        var revisedMood = mood.content
        revisedMood.name = "Revised mood"
        revisedMood.category = .bad
        revisedMood.isArchived = true
        try FeltStore.saveDefinition(revisedMood, editing: mood, in: context)
        var revisedMeasure = measure.content
        revisedMeasure.measurement = MeasurementConfiguration(min: 0, max: 0.5, step: 0.1, unit: "L")
        try FeltStore.saveDefinition(revisedMeasure, editing: measure, in: context)
        return entry.id
    }
}
