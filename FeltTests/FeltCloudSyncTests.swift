import Foundation
import SwiftData
import Testing
@testable import Felt

@MainActor
struct FeltCloudSyncTests {
    @Test func independentStarterLibrariesHaveTheSameCloudIdentities() throws {
        let first = try seededStore()
        let second = try seededStore()
        let left = try snapshot(first)
        let right = try snapshot(second)
        #expect(!left.isEmpty)
        #expect(left.mapValues(\.digest) == right.mapValues(\.digest))
    }

    @Test func incrementalEntryVersionsReuseUnchangedPayloadsAndInvalidateOnLibraryChanges() throws {
        let store = try seededStore()
        let context = store.mainContext
        let attachment = JournalAttachment(fileName: "fixture.txt", type: "public.plain-text", data: Data(repeating: 1, count: 1_024))
        let mediaEntry = try FeltStore.saveEntry(.init(note: "Attachment", attachments: [attachment]), in: context)
        let note = try FeltStore.saveEntry(.init(note: "Note"), in: context)
        let mediaName = FeltCloudRecord.key("entry", mediaEntry.id)
        let noteName = FeltCloudRecord.key("entry", note.id)
        let sync = FeltCloudSync()
        let before = try sync.refreshVersions(in: context)
        #expect(before[mediaName]?.digest == (try snapshot(store))[mediaName]?.digest)

        var changedNote = note.content
        changedNote.note = "Edited note"
        try FeltStore.saveEntry(changedNote, replacing: note.content, in: context)
        sync.didCommit(in: context, changedEntryNames: [noteName])
        // Change a second fixture without reporting it to distinguish version
        // reuse from silently rebuilding the full journal on a targeted pass.
        try mediaEntry.sealAsPrivate()
        try context.save()
        let targeted = try sync.refreshVersions(in: context)
        #expect(targeted[noteName]?.digest != before[noteName]?.digest)
        #expect(targeted[mediaName]?.digest == before[mediaName]?.digest)

        try FeltStore.delete(note, in: context)
        sync.didCommit(in: context, changedEntryNames: [noteName])
        #expect(try sync.refreshVersions(in: context)[noteName] == nil)
        sync.didCommit(in: context, changedEntryNames: nil)
        let refreshed = try sync.refreshVersions(in: context)
        #expect(refreshed[mediaName]?.digest != before[mediaName]?.digest)
        #expect(refreshed[mediaName]?.digest == (try snapshot(store))[mediaName]?.digest)
    }

    @Test func changesPreserveEditsAndCarryDeletesAcrossDevices() throws {
        let earlier = Date(timeIntervalSince1970: 100)
        let later = earlier.addingTimeInterval(5)
        let deleted = FeltCloudChange.deleted

        #expect(FeltCloudChange.direction(local: "edit", localDate: nil, remote: "starter", remoteDate: nil,
                                         common: nil, starter: "starter") == .upload)
        #expect(FeltCloudChange.direction(local: "starter", localDate: nil, remote: "edit", remoteDate: nil,
                                         common: nil, starter: "starter") == .download)
        #expect(FeltCloudChange.direction(local: nil, localDate: nil, remote: "saved", remoteDate: earlier,
                                         common: "saved", starter: nil) == .upload)
        #expect(FeltCloudChange.direction(local: "saved", localDate: earlier, remote: deleted, remoteDate: nil,
                                         common: "saved", starter: nil) == .download)
        #expect(FeltCloudChange.direction(local: "changed", localDate: later, remote: deleted, remoteDate: nil,
                                         common: "saved", starter: nil) == .upload)
        #expect(FeltCloudChange.direction(local: "earlier edit", localDate: earlier, remote: "later edit", remoteDate: later,
                                         common: "original", starter: nil) == .download)
        #expect(FeltCloudChange.direction(local: "later edit", localDate: later, remote: "earlier edit", remoteDate: earlier,
                                         common: "original", starter: nil) == .upload)
        #expect(FeltCloudChange.direction(local: nil, localDate: nil, remote: deleted, remoteDate: nil,
                                         common: deleted, starter: nil) == .settled)
    }

    @Test func applyIsIdempotentAndDoesNotOverwriteAnInFlightLocalEdit() throws {
        let first = try seededStore()
        let second = try seededStore()
        let attachment = JournalAttachment(fileName: "fixture.txt", type: "public.plain-text", data: Data("sample".utf8))
        let local = try FeltStore.saveEntry(.init(note: "Private", attachments: [attachment], isPrivate: true), in: first.mainContext)
        let name = FeltCloudRecord.key("entry", local.id)
        let exported = try #require(snapshot(first)[name])
        let imported = try JSONDecoder().decode(FeltCloudRecord.self, from: exported.bytes)
        #expect(imported.name == name)
        let received = FeltStore.CloudChange(name: name, before: nil, record: imported)
        try FeltStore.applyCloudChanges([received], in: second.mainContext)
        try FeltStore.applyCloudChanges([received], in: second.mainContext)
        let rows = try second.mainContext.fetch(FetchDescriptor<JournalEntry>())
        #expect(rows.count == 1)
        let entry = try #require(rows.first)
        #expect(entry.content == local.content)
        #expect(entry.createdAt == local.createdAt && entry.modifiedAt == local.modifiedAt)

        let previous = try #require(snapshot(second)[name]).digest
        var draft = entry.content
        draft.note = "Edited while iCloud was downloading"
        _ = try FeltStore.saveEntry(draft, replacing: entry.content, in: second.mainContext)
        try FeltStore.applyCloudChanges([.init(name: name, before: previous, record: nil, entryID: entry.id)], in: second.mainContext)
        #expect(entry.note == draft.note)
        let current = try #require(snapshot(second)[name]).digest
        try FeltStore.applyCloudChanges([.init(name: name, before: current, record: nil, entryID: entry.id)], in: second.mainContext)
        #expect(try second.mainContext.fetchCount(FetchDescriptor<JournalEntry>()) == 0)
    }

    @Test func retriesAConflictingDownloadWithoutLosingTheRemoteEdit() throws {
        let local = try seededStore()
        let remote = try seededStore()
        let entry = try FeltStore.saveEntry(.init(note: "Original"), in: local.mainContext)
        let name = FeltCloudRecord.key("entry", entry.id)
        let original = try #require(snapshot(local)[name])
        try FeltStore.applyCloudChanges([.init(name: name, before: nil, record: original.record)], in: remote.mainContext)
        let remoteEntry = try #require(try remote.mainContext.fetch(FetchDescriptor<JournalEntry>()).first)
        var remoteContent = remoteEntry.content
        remoteContent.note = "Edited on another device"
        _ = try FeltStore.saveEntry(remoteContent, replacing: remoteEntry.content, in: remote.mainContext)
        let other = try FeltStore.saveEntry(.init(note: "Independent new entry"), in: remote.mainContext)
        let otherName = FeltCloudRecord.key("entry", other.id)
        let remoteSnapshot = try snapshot(remote)
        let edited = try #require(remoteSnapshot[name])
        let independent = try #require(remoteSnapshot[otherName])
        let previousToken = Data([1])
        let nextToken = Data([2])
        let previousSync = Date(timeIntervalSince1970: 100)
        let retryDate = previousSync.addingTimeInterval(10)
        var checkpoint = FeltCloudSync.Checkpoint(account: "test", common: [name: original.digest],
                                                  token: previousToken, lastSync: previousSync)
        #expect(FeltCloudChange.direction(local: original.digest, localDate: original.record.editedAt,
                                         remote: edited.digest, remoteDate: edited.record.editedAt,
                                         common: checkpoint.common[name], starter: nil) == .download)

        // A media batch can commit and save its ancestor before the rest of the pull.
        let independentlySkipped = try FeltStore.applyCloudChanges([
            .init(name: otherName, before: nil, record: independent.record)
        ], in: local.mainContext)
        checkpoint.recordDownloadBatch([otherName: independent.digest], skipped: independentlySkipped)
        checkpoint = try JSONDecoder().decode(FeltCloudSync.Checkpoint.self, from: JSONEncoder().encode(checkpoint))
        #expect(checkpoint.token == previousToken && checkpoint.lastSync == previousSync)
        #expect(checkpoint.common[otherName] == independent.digest)
        #expect(FeltCloudChange.direction(local: independent.digest, localDate: independent.record.editedAt,
                                         remote: independent.digest, remoteDate: independent.record.editedAt,
                                         common: checkpoint.common[otherName], starter: nil) == .settled)

        // A local deletion committed after planning invalidates only its own downloaded row.
        try FeltStore.delete(entry, in: local.mainContext)
        let skipped = try FeltStore.applyCloudChanges([
            .init(name: name, before: original.digest, record: edited.record)
        ], in: local.mainContext)
        #expect(skipped == [name])
        checkpoint.recordDownloadBatch([name: edited.digest], skipped: skipped)
        let firstCompleted = checkpoint.finishPass(skipped: skipped, nextToken: nextToken, at: retryDate)
        #expect(!firstCompleted)
        #expect(checkpoint.token == previousToken && checkpoint.lastSync == previousSync)
        #expect(checkpoint.common[name] == original.digest && checkpoint.common[otherName] == independent.digest)
        let afterFirstPass = try snapshot(local)
        #expect(afterFirstPass[name] == nil && afterFirstPass[otherName]?.digest == independent.digest)

        // Replaying the server changes still sees a concurrent edit and delete.
        #expect(FeltCloudChange.direction(local: nil, localDate: nil, remote: edited.digest,
                                         remoteDate: edited.record.editedAt, common: checkpoint.common[name], starter: nil) == .download)
        let retrySkipped = try FeltStore.applyCloudChanges([.init(name: name, before: nil, record: edited.record)], in: local.mainContext)
        checkpoint.recordDownloadBatch([name: edited.digest], skipped: retrySkipped)
        let retryCompleted = checkpoint.finishPass(skipped: retrySkipped, nextToken: nextToken, at: retryDate)
        #expect(retryCompleted && checkpoint.token == nextToken && checkpoint.lastSync == retryDate)
        #expect(checkpoint.common[name] == edited.digest)
        #expect(try snapshot(local)[name]?.digest == edited.digest)
    }

    @Test func privacyBatchDoesNotMaskLaterJournalEditsOrResurrectTombstones() throws {
        let store = try seededStore()
        let context = store.mainContext
        let group = TrackingGroup(kind: .activity, content: .init(name: "Private fixtures"))
        context.insert(group)
        let action = try FeltStore.saveDefinition(.init(kind: .activity, name: "Fixture", group: group.name), in: context)
        let media = JournalAttachment(fileName: "sample.txt", type: "public.plain-text", data: Data("media".utf8))
        let deleted = try FeltStore.saveEntry(.init(note: "Deleted remotely", activities: [action.activityObservation()],
                                                   attachments: [media]), in: context)
        let edited = try FeltStore.saveEntry(.init(note: "Edited locally", activities: [action.activityObservation()]), in: context)
        let deletedID = deleted.id
        let editedID = edited.id
        let deletedName = FeltCloudRecord.key("entry", deletedID)
        let editedName = FeltCloudRecord.key("entry", editedID)
        let originals = try snapshot(store)
        let deletedBefore = try #require(originals[deletedName])
        let editedBefore = try #require(originals[editedName])

        let rule = FeltCloudRecord.privacy(.init(group: group.id, isSensitive: true, concealsLogging: false))
        #expect(FeltCloudRecord.affectsPrivacy(rule.name))
        #expect(try FeltStore.applyCloudChanges([.init(name: rule.name, before: nil, record: rule)], in: context).isEmpty)
        #expect(deleted.content.isPrivate == true)
        let sealedSnapshots = try snapshot(store)
        let sealed = try #require(sealedSnapshots[deletedName])
        #expect(sealed.digest != deletedBefore.digest)
        #expect(try sealed.matchesBeforePrivacySeal(deletedBefore.digest))

        var localEdit = edited.content
        localEdit.note = "Edit made while the next batch was downloading"
        try FeltStore.saveEntry(localEdit, replacing: edited.content, in: context)
        let skipped = try FeltStore.applyCloudChanges([
            .init(name: deletedName, before: deletedBefore.digest, record: nil, entryID: deletedID),
            .init(name: editedName, before: editedBefore.digest, record: nil, entryID: editedID)
        ], in: context)
        #expect(skipped == [editedName])
        #expect(try context.fetchCount(FetchDescriptor<JournalEntry>()) == 1)
        #expect(edited.content == localEdit)

        // Journal assets that arrive after their privacy batch are protected
        // even if an older writer did not include an explicit private flag.
        let remote = EntryContent(note: "Protected before display", activities: [action.activityObservation()], attachments: [media])
        let record = FeltCloudRecord.entry(.init(content: remote, createdAt: .now, modifiedAt: .now))
        #expect(try FeltStore.applyCloudChanges([.init(name: record.name, before: nil, record: record)], in: context).isEmpty)
        let rows = try context.fetch(FetchDescriptor<JournalEntry>())
        let incoming = try #require(rows.first { $0.id == remote.entryID })
        #expect(incoming.content.isPrivate == true && incoming.content.attachments == [media])
    }

    @Test func downloadBatchesLimitAssetBytesAndRecordCount() {
        let mib = 1024 * 1024
        // A single entry can exceed the batch budget after base64 encoding.
        // It remains readable in a batch of its own, even on a first pull.
        let estimates = [20 * mib, 20 * mib, 33 * mib] + Array(repeating: mib, count: 40)
        let batches = FeltCloudTransport.batches(estimates, bytes: { $0 })
        #expect(batches.map(\.count) == [1, 1, 1, 32, 8])
        #expect(FeltCloudTransport.batches(Array(repeating: 0, count: 73), bytes: { $0 }).map(\.count) == [36, 36, 1])
    }

    @Test func anOpenEditorCannotReplaceAnIncomingEditOrRecreateADeletedEntry() throws {
        let store = try seededStore()
        let context = store.mainContext
        let entry = try FeltStore.saveEntry(.init(note: "Original note"), in: context)
        let original = entry.content
        let name = FeltCloudRecord.key("entry", original.entryID)
        let previous = try #require(snapshot(store)[name])
        var draft = original
        draft.title = "Typed in the open editor"

        // A cloud snapshot can carry different content with the same edit timestamp.
        var remote = original
        remote.note = "New cloud note"
        let remoteRecord = FeltCloudRecord.entry(.init(content: remote, createdAt: entry.createdAt, modifiedAt: entry.modifiedAt))
        try FeltStore.applyCloudChanges([.init(name: name, before: previous.digest, record: remoteRecord)], in: context)
        #expect(throws: FeltStoreError.entryChanged) { try FeltStore.saveEntry(draft, replacing: original, in: context) }
        #expect(entry.content == remote)

        try FeltStore.delete(entry, in: context)
        #expect(throws: FeltStoreError.entryDeleted) { try FeltStore.saveEntry(draft, replacing: original, in: context) }
        #expect(try context.fetchCount(FetchDescriptor<JournalEntry>()) == 0)
    }

    @Test func habitRuleSyncsAsAnEditAndAnEarlierPayloadStillDecodes() throws {
        let first = try seededStore()
        let second = try seededStore()
        let habit = Habit(name: "Walk")
        let definition = try #require(first.mainContext.fetch(FetchDescriptor<TrackingDefinition>()).first {
            $0.kind == .activity && !$0.isArchived
        })
        try FeltStore.insert(habit, in: first.mainContext)
        let name = FeltCloudRecord.key("habit", habit.id)
        let unlinked = try #require(snapshot(first)[name])
        // Portable backups and the old cloud format omit the protection marker.
        let legacyPayload = try #require(FeltStore.makeBackup(in: first.mainContext).habits.first)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let legacyBytes = try encoder.encode(FeltCloudRecord.habit(legacyPayload))
        let old = try JSONDecoder().decode(FeltCloudRecord.self, from: legacyBytes)
        #expect(old.wireVersion == 1 && unlinked.record.wireVersion == 2)
        let legacyDigest = FeltCloudRecord.digest(legacyBytes)
        #expect(unlinked.digest != legacyDigest && unlinked.legacyDigest == legacyDigest)
        // An unchanged goal upgrades normally, but its format change must not
        // override a real remote deletion received during the upgrade.
        #expect(FeltCloudChange.direction(local: unlinked.digest, localDate: unlinked.record.editedAt,
                                         remote: legacyDigest, remoteDate: nil, common: legacyDigest, starter: nil,
                                         legacyLocalDigest: unlinked.legacyDigest) == .upload)
        #expect(FeltCloudChange.direction(local: unlinked.digest, localDate: unlinked.record.editedAt,
                                         remote: FeltCloudChange.deleted, remoteDate: nil, common: legacyDigest, starter: nil,
                                         legacyLocalDigest: unlinked.legacyDigest) == .download)
        #expect(FeltCloudTransport.Write(name: name, original: nil, snapshot: nil, originalChangeTag: nil).version == 2)
        let completionName = FeltCloudRecord.key("completion", habit.id, "1:2026:12:1")
        #expect(FeltCloudTransport.Write(name: completionName, original: nil, snapshot: nil, originalChangeTag: nil).version == 1)
        try FeltStore.applyCloudChanges([.init(name: name, before: nil, record: old)], in: second.mainContext)
        #expect(try second.mainContext.fetchCount(FetchDescriptor<HabitLogLink>()) == 0)

        try FeltStore.update(habit, name: habit.name, logRule: .observations([definition.id]), in: first.mainContext)
        let linked = try #require(snapshot(first)[name])
        #expect(FeltCloudChange.direction(local: linked.digest, localDate: linked.record.editedAt, remote: FeltCloudChange.deleted,
                                         remoteDate: nil, common: legacyDigest, starter: nil, legacyLocalDigest: linked.legacyDigest) == .upload)
        let change = try JSONDecoder().decode(FeltCloudRecord.self, from: linked.bytes)
        try FeltStore.applyCloudChanges([.init(name: name, before: unlinked.digest, record: change)], in: second.mainContext)
        let synced = try #require(snapshot(second)[name])
        #expect(synced.digest == linked.digest)
        let links = try second.mainContext.fetch(FetchDescriptor<HabitLogLink>())
        #expect(links.first?.rule == .observations([definition.id]))

        // A version-one rewrite may carry a name change without knowledge of the rule.
        let renamed = FeltBackup.SavedHabit(id: habit.id, name: "Daily walk", symbol: habit.symbol, createdAt: habit.createdAt,
                                          modifiedAt: Date.now, isArchived: false)
        try FeltStore.applyCloudChanges([.init(name: name, before: synced.digest, record: .habit(renamed))], in: second.mainContext)
        #expect(try second.mainContext.fetch(FetchDescriptor<Habit>()).first?.name == "Daily walk")
        #expect(try second.mainContext.fetch(FetchDescriptor<HabitLogLink>()).first?.rule == .observations([definition.id]))
        let afterLegacy = try #require(snapshot(second)[name])

        try FeltStore.update(habit, name: habit.name, logRule: .untickWhenLogged([definition.id]), in: first.mainContext)
        let untick = try #require(snapshot(first)[name])
        // A previous client can still read the habit, without treating the activity as a completion.
        switch try JSONDecoder().decode(LegacyHabitRecord.self, from: untick.bytes) {
        case .habit(let payload):
            #expect(payload.id == habit.id)
            #expect(payload.logRule == nil)
        }
        let untickChange = try JSONDecoder().decode(FeltCloudRecord.self, from: untick.bytes)
        try FeltStore.applyCloudChanges([.init(name: name, before: afterLegacy.digest, record: untickChange)], in: second.mainContext)
        let syncedUntick = try #require(snapshot(second)[name])
        #expect(syncedUntick.digest == untick.digest)
        let untickMarkers = try second.mainContext.fetch(FetchDescriptor<HabitLogUntick>())
        #expect(untickMarkers.map(\.habitID) == [habit.id])

        try FeltStore.update(habit, name: habit.name, logRule: nil, in: first.mainContext)
        let removed = try #require(snapshot(first)[name])
        try FeltStore.applyCloudChanges([.init(name: name, before: syncedUntick.digest, record: removed.record)], in: second.mainContext)
        #expect(try second.mainContext.fetchCount(FetchDescriptor<HabitLogLink>()) == 0)
        #expect(try second.mainContext.fetchCount(FetchDescriptor<HabitLogUntick>()) == 0)
        #expect(try second.mainContext.fetchCount(FetchDescriptor<Habit>()) == 1)
    }

    /// The pre-untick client accepts only its two original rule variants.
    private enum LegacyHabitRecord: Decodable {
        case habit(Payload)

        struct Payload: Decodable {
            let id: UUID
            let logRule: Rule?
        }

        enum Rule: Decodable {
            case anyEntry
            case observations([UUID])
        }
    }

    private func seededStore() throws -> ModelContainer {
        let container = try FeltStore.makeContainer(inMemory: true)
        try FeltStore.seedDefinitions(in: container.mainContext)
        return container
    }

    private func snapshot(_ store: ModelContainer) throws -> [String: FeltCloudRecord.Snapshot] {
        try FeltCloudRecord.snapshots(FeltStore.makeBackup(in: store.mainContext))
    }
}
