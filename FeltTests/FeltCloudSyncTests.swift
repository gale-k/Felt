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
        _ = try FeltStore.saveEntry(draft, editing: entry, in: second.mainContext)
        try FeltStore.applyCloudChanges([.init(name: name, before: previous, record: nil)], in: second.mainContext)
        #expect(entry.note == draft.note)
        let current = try #require(snapshot(second)[name]).digest
        try FeltStore.applyCloudChanges([.init(name: name, before: current, record: nil)], in: second.mainContext)
        #expect(try second.mainContext.fetchCount(FetchDescriptor<JournalEntry>()) == 0)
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
