import CloudKit
import Observation
import SwiftData
import SwiftUI

/// The local store remains the source for the UI, even when iCloud is
/// disabled, unavailable or still reconciling changes.
@MainActor
@Observable
final class FeltCloudSync {
    private static let enabledKey = "felt.cloudSync.enabled"

    static var supported: Bool {
        #if FELT_WITHOUT_CLOUDKIT
        false
        #elseif DEBUG
        !ProcessInfo.processInfo.arguments.contains("--uitesting-memory")
            && ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil
        #else
        true
        #endif
    }

    private(set) var enabled = FeltCloudSync.supported && UserDefaults.standard.bool(forKey: "felt.cloudSync.enabled")
    private(set) var status = "Ready to sync"
    private(set) var lastSync: Date?
    private(set) var working = false
    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private var needsRetry = false
    @ObservationIgnored private var applyingCloud = false
    @ObservationIgnored private var localVersions: [String: LocalVersion]?
    @ObservationIgnored private var dirtyEntries: Set<String> = []
    @ObservationIgnored private var starterDigests: [String: String]?

    struct LocalVersion {
        let digest: String
        let editedAt: Date?
        let bytes: Int
        let legacyDigest: String?
        let entryID: UUID?
        let hasSealedPrivacy: Bool

        init(_ snapshot: FeltCloudRecord.Snapshot) {
            digest = snapshot.digest
            editedAt = snapshot.record.editedAt
            bytes = snapshot.bytes.count
            legacyDigest = snapshot.legacyDigest
            if case .entry(let entry) = snapshot.record {
                entryID = entry.content.entryID
                hasSealedPrivacy = entry.content.isPrivate == true
            } else {
                entryID = nil
                hasSealedPrivacy = false
            }
        }
    }

    private struct PlannedWrite {
        let name: String
        let original: String?
        let local: LocalVersion?
        let originalChangeTag: String?
    }

    private struct DownloadedChange {
        let change: FeltStore.CloudChange
        let digest: String
    }

    struct Checkpoint: Codable {
        let account: String
        var common: [String: String] = [:]
        var token: Data?
        var lastSync: Date?

        /// Store settled rows as they arrive. A failed row keeps its ancestor
        /// and the cursor stays available for replay after an interruption.
        mutating func recordDownloadBatch(_ downloads: [String: String], skipped: Set<String>) {
            for (name, digest) in downloads where !skipped.contains(name) { common[name] = digest }
        }

        mutating func finishPass(skipped: Set<String>, nextToken: Data, at date: Date) -> Bool {
            guard skipped.isEmpty else { return false }
            token = nextToken
            lastSync = date
            return true
        }
    }

    func setEnabled(_ enabled: Bool, in context: ModelContext) {
        guard Self.supported else { return }
        self.enabled = enabled
        UserDefaults.standard.set(enabled, forKey: Self.enabledKey)
        if enabled {
            request(in: context)
        } else {
            work?.cancel()
            needsRetry = false
            localVersions = nil
            dirtyEntries.removeAll()
            status = "Sync is off"
        }
    }

    func didCommit(in context: ModelContext, changedEntryNames: Set<String>?) {
        invalidateVersions(for: changedEntryNames)
        if !applyingCloud { request(in: context, delay: .seconds(1)) }
    }

    private func invalidateVersions(for entryNames: Set<String>?) {
        if let entryNames {
            dirtyEntries.formUnion(entryNames)
        } else {
            localVersions = nil
            dirtyEntries.removeAll()
        }
    }

    func refreshVersions(in context: ModelContext) throws -> [String: LocalVersion] {
        if let localVersions, dirtyEntries.isEmpty { return localVersions }
        let needsFullRefresh = localVersions == nil
        var versions = try localVersions ?? FeltCloudRecord.snapshots(FeltStore.makeBackup(in: context, includesEntries: false))
            .mapValues(LocalVersion.init)
        let entries = try FeltStore.cloudEntryGroups(in: context)
        let privacy = try SensitiveJournalPolicy.load(in: context)
        // Initial discovery serializes one row at a time. Subsequent journal
        // commits replace or remove only those versions they actually changed.
        for name in needsFullRefresh ? Set(entries.keys) : dirtyEntries {
            versions[name] = try FeltStore.cloudEntrySnapshot(entries[name, default: []], privacy: privacy).map(LocalVersion.init)
        }
        localVersions = versions
        dirtyEntries.removeAll()
        return versions
    }

    func accountChanged(in context: ModelContext) {
        work?.cancel()
        request(in: context)
    }

    func request(in context: ModelContext, delay: Duration = .zero) {
        guard enabled, Self.supported else { return }
        if work != nil {
            needsRetry = true
            return
        }
        working = true
        status = "Syncing with iCloud"
        work = Task {
            defer {
                work = nil
                working = false
                if needsRetry {
                    needsRetry = false
                    request(in: context, delay: .seconds(1))
                }
            }
            do {
                try await Task.sleep(for: delay)
                let completed = try await synchronize(in: context)
                status = completed ? "iCloud sync is up to date" : "Waiting to finish syncing"
            } catch is CancellationError {
                status = enabled ? "Waiting to sync" : "Sync is off"
            } catch {
                status = Self.message(for: error)
            }
        }
    }

    private func synchronize(in context: ModelContext) async throws -> Bool {
        let transport = FeltCloudTransport()
        let account = try await transport.account()
        let location = try checkpointURL()
        var state = try readCheckpoint(at: location)
        if let state, state.account != account { throw FeltCloudIssue.accountChanged }
        if state == nil {
            // Bind before exporting anything, even if the app is interrupted
            // during the first upload.
            let initial = Checkpoint(account: account)
            try writeCheckpoint(initial, at: location)
            state = initial
        }
        guard var checkpoint = state else { throw FeltCloudIssue.missingSyncState }
        lastSync = checkpoint.lastSync
        let token = try checkpoint.token.flatMap {
            try NSKeyedUnarchiver.unarchivedObject(ofClass: CKServerChangeToken.self, from: $0)
        }
        // The incremental feed can omit a tombstone already in the checkpoint.
        // Pull its current metadata before an explicit recovery can replace it.
        let pendingRestores = try context.fetch(FetchDescriptor<FeltCloudRestoreIntent>())
        let needsDeletionTags = pendingRestores.contains { checkpoint.common[$0.recordName] == FeltCloudChange.deleted }
        let changes = try await transport.changes(since: needsDeletionTags ? nil : token, account: account)
        if starterDigests == nil {
            let starter = try FeltStore.makeContainer(inMemory: true)
            try FeltStore.seedDefinitions(in: starter.mainContext)
            starterDigests = try FeltCloudRecord.snapshots(FeltStore.makeBackup(in: starter.mainContext)).mapValues(\.digest)
        }

        let local = try refreshVersions(in: context)
        let names = Set(local.keys).union(checkpoint.common.keys).union(changes.records.keys)
        var writes: [PlannedWrite] = []
        var downloads: [FeltCloudTransport.Remote] = []
        var conflictPrivacy: SensitiveJournalPolicy?
        let restoreIntents = Dictionary(try context.fetch(FetchDescriptor<FeltCloudRestoreIntent>()).map { ($0.recordName, $0) },
                                        uniquingKeysWith: { first, _ in first })
        let restoreIDs = restoreIntents.mapValues(\.persistentModelID)
        var restoreAttempts: [(FeltCloudRestoreIntent, deletionTag: String?)] = []

        for name in names.sorted() {
            try Task.checkCancellation()
            let here = local[name]
            let changed = changes.records[name]
            let common = checkpoint.common[name]
            let missing = changes.reset || changes.removed.contains(name)
            let there = changed?.digest ?? (missing ? nil : common)
            var direction = FeltCloudChange.direction(local: here?.digest, localDate: here?.editedAt,
                                                      remote: there, remoteDate: changed?.date,
                                                      common: common, starter: starterDigests?[name],
                                                      legacyLocalDigest: here?.legacyDigest)
            if direction == .upload, let here, here.hasSealedPrivacy, let id = here.entryID,
               let common, let changed, changed.digest != common {
                // If an interrupted pull sealed this entry before receiving its
                // edit or deletion, replay must recognise the same local version.
                let privacy = try conflictPrivacy ?? SensitiveJournalPolicy.load(in: context)
                conflictPrivacy = privacy
                let entries = try FeltStore.cloudEntryGroups(in: context, ids: [id])
                if let snapshot = try FeltStore.cloudEntrySnapshot(entries[name, default: []], privacy: privacy),
                   try snapshot.matchesBeforePrivacySeal(common) {
                    direction = .download
                }
            }
            var restoreTag: String?
            if let intent = restoreIntents[name], here != nil {
                if there == FeltCloudChange.deleted {
                    guard let tag = changed?.record.recordChangeTag else {
                        // A restore committed while the incremental fetch was in flight.
                        needsRetry = true
                        throw FeltCloudIssue.conflictingRecord
                    }
                    restoreTag = tag
                    direction = intent.direction(againstDeletionTag: tag)
                }
                restoreAttempts.append((intent, restoreTag))
            }
            switch direction {
            case .settled:
                checkpoint.common[name] = there
            case .upload:
                writes.append(.init(name: name, original: there, local: here, originalChangeTag: restoreTag))
            case .download:
                guard let changed else { throw FeltCloudIssue.invalidRecord }
                downloads.append(changed)
            }
        }

        // Persist the attempted version before an upload so an interrupted
        // recovery cannot overwrite a subsequent, distinct cloud deletion.
        if !restoreAttempts.isEmpty {
            try FeltStore.commit(in: context, notifiesObservers: false) {
                for (intent, tag) in restoreAttempts { intent.beginReconciliation(deletionTag: tag) }
            }
        }

        // Send planned edits before applying changes that may alter their
        // digests, and verify the account again at each download commit.
        try await transport.requireAccount(account)
        for batch in FeltCloudTransport.batches(writes, bytes: { $0.local?.bytes ?? 0 }) {
            let payloads = try prepareWrites(batch, in: context)
            try await transport.upload(payloads, account: account)
            // Keep completed upload progress while retaining the old pull
            // cursor, including if a later batch hits a conflict or interruption.
            for write in payloads { checkpoint.common[write.name] = write.digest }
            try writeCheckpoint(checkpoint, at: location)
        }
        func applyBatch(_ imports: [DownloadedChange]) async throws -> Set<String> {
            try await transport.requireAccount(account)
            let skipped = try applyDownloads(imports.map(\.change), in: context)
            checkpoint.recordDownloadBatch(Dictionary(uniqueKeysWithValues: imports.map { ($0.change.name, $0.digest) }),
                                           skipped: skipped)
            try writeCheckpoint(checkpoint, at: location)
            return skipped
        }

        let library = downloads.filter { !FeltCloudRecord.isEntryName($0.name) }
        let entries = downloads.filter { FeltCloudRecord.isEntryName($0.name) }
        var skipped: Set<String> = []
        if !library.isEmpty {
            // Apply the complete privacy policy before exposing journal media.
            // The library has no journal attachments, and applying it once
            // also avoids re-encoding the full goal history for every batch.
            var libraryChanges: [DownloadedChange] = []
            for batch in FeltCloudTransport.batches(library, bytes: { $0.downloadBytes }) {
                libraryChanges += try await loadDownloadBatch(batch, transport: transport, local: local)
            }
            skipped = try await applyBatch(libraryChanges)
        }
        if !skipped.contains(where: FeltCloudRecord.affectsPrivacy) {
            for batch in FeltCloudTransport.batches(entries, bytes: { $0.downloadBytes }) {
                // The decoded attachments and the matching local models are
                // released at the end of this iteration.
                let imports = try await loadDownloadBatch(batch, transport: transport, local: local)
                skipped.formUnion(try await applyBatch(imports))
            }
        } else {
            // A concurrent classification edit leaves this pass without a
            // fully reconciled policy. Replay its journal imports and intents.
            skipped.formUnion(entries.map(\.name))
        }
        if !skipped.isEmpty { needsRetry = true }

        try Task.checkCancellation()
        let nextToken = try NSKeyedArchiver.archivedData(withRootObject: changes.token, requiringSecureCoding: true)
        let completed = checkpoint.finishPass(skipped: skipped, nextToken: nextToken, at: .now)
        try writeCheckpoint(checkpoint, at: location)
        if !restoreIDs.isEmpty {
            // A new restore may have replaced a marker while the server was
            // doing work. Retire only the same record after its checkpoint is saved.
            try FeltStore.commit(in: context, notifiesObservers: false) {
                for intent in try context.fetch(FetchDescriptor<FeltCloudRestoreIntent>())
                where restoreIDs[intent.recordName] == intent.persistentModelID && !skipped.contains(intent.recordName) {
                    context.delete(intent)
                }
            }
        }
        lastSync = checkpoint.lastSync
        return completed
    }

    private func loadDownloadBatch(_ batch: ArraySlice<FeltCloudTransport.Remote>, transport: FeltCloudTransport,
                                   local: [String: LocalVersion]) async throws -> [DownloadedChange] {
        let records = try await transport.downloadBatch(Array(batch))
        return batch.map { remote in
            let before = local[remote.name]
            return DownloadedChange(change: .init(name: remote.name, before: before?.digest, record: records[remote.name],
                                                  entryID: before?.entryID), digest: remote.digest)
        }
    }

    private func applyDownloads(_ imports: [FeltStore.CloudChange], in context: ModelContext) throws -> Set<String> {
        applyingCloud = true
        defer { applyingCloud = false }
        let skipped = try FeltStore.applyCloudChanges(imports, in: context)
        let names = Set(imports.map(\.name)).subtracting(skipped)
        if imports.contains(where: { FeltCloudRecord.affectsPrivacy($0.name) }) {
            // Even a skipped classifier can seal previously protected history.
            invalidateVersions(for: nil)
        } else if !names.isEmpty {
            invalidateVersions(for: names.allSatisfy(FeltCloudRecord.isEntryName) ? names : nil)
        }
        // Re-publish imported legacy habits in the format older writers cannot overwrite.
        if imports.contains(where: { change in
            guard !skipped.contains(change.name), let record = change.record, case .habit = record else { return false }
            return record.wireVersion == 1
        }) {
            needsRetry = true
        }
        return skipped
    }

    private func prepareWrites(_ batch: ArraySlice<PlannedWrite>, in context: ModelContext) throws -> [FeltCloudTransport.Write] {
        let needsEntries = batch.contains { FeltCloudRecord.isEntryName($0.name) }
        let needsLibrary = batch.contains { !FeltCloudRecord.isEntryName($0.name) }
        let entries = needsEntries ? try FeltStore.cloudEntryGroups(in: context) : [:]
        let privacy = needsEntries ? try SensitiveJournalPolicy.load(in: context) : SensitiveJournalPolicy()
        let library = needsLibrary ? try FeltCloudRecord.snapshots(FeltStore.makeBackup(in: context, includesEntries: false)) : [:]
        // Materialize only one bounded batch and recheck the local version
        // after any awaited work before sending its payload or deletion.
        return try batch.map { write in
            let snapshot = if FeltCloudRecord.isEntryName(write.name) {
                try FeltStore.cloudEntrySnapshot(entries[write.name, default: []], privacy: privacy)
            } else {
                library[write.name]
            }
            guard snapshot?.digest == write.local?.digest else {
                needsRetry = true
                throw FeltCloudIssue.conflictingRecord
            }
            return .init(name: write.name, original: write.original, snapshot: snapshot, originalChangeTag: write.originalChangeTag)
        }
    }

    private func checkpointURL() throws -> URL {
        let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                  appropriateFor: nil, create: true)
        var directory = support.appending(path: "Felt Cloud Sync", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // This cursor describes one local installation, not the journal it tracks.
        var attributes = URLResourceValues()
        attributes.isExcludedFromBackup = true
        try directory.setResourceValues(attributes)
        return directory.appending(path: "checkpoint.json")
    }

    private func readCheckpoint(at location: URL) throws -> Checkpoint? {
        do {
            return try JSONDecoder().decode(Checkpoint.self, from: Data(contentsOf: location))
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        } catch {
            throw FeltCloudIssue.missingSyncState
        }
    }

    private func writeCheckpoint(_ checkpoint: Checkpoint, at location: URL) throws {
        let data = try JSONEncoder().encode(checkpoint)
        #if os(iOS)
        try data.write(to: location, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #else
        try data.write(to: location, options: .atomic)
        #endif
    }

    private static func message(for error: Error) -> String {
        if let error = error as? FeltCloudIssue { return error.localizedDescription }
        switch (error as? CKError)?.code {
        case .notAuthenticated: return FeltCloudIssue.accountUnavailable.localizedDescription
        case .missingEntitlement, .badContainer, .permissionFailure:
            return "This build couldn’t access Felt’s iCloud container."
        case .quotaExceeded: return "Your iCloud storage is full. Felt will retry after space becomes available."
        case .serverRecordChanged: return FeltCloudIssue.conflictingRecord.localizedDescription
        default: return "iCloud sync paused. Felt will retry automatically."
        }
    }
}
