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
    @ObservationIgnored private var starterDigests: [String: String]?

    private struct LocalVersion {
        let digest: String
        let editedAt: Date?
    }

    struct Checkpoint: Codable {
        let account: String
        var common: [String: String] = [:]
        var token: Data?
        var lastSync: Date?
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
            status = "Sync is off"
        }
    }

    func didCommit(in context: ModelContext) {
        localVersions = nil
        if !applyingCloud { request(in: context, delay: .seconds(1)) }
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
                try await synchronize(in: context)
                status = "iCloud sync is up to date"
            } catch is CancellationError {
                status = enabled ? "Waiting to sync" : "Sync is off"
            } catch {
                status = Self.message(for: error)
            }
        }
    }

    private func synchronize(in context: ModelContext) async throws {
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
        let changes = try await transport.changes(since: token, account: account)
        if starterDigests == nil {
            let starter = try FeltStore.makeContainer(inMemory: true)
            try FeltStore.seedDefinitions(in: starter.mainContext)
            starterDigests = try FeltCloudRecord.snapshots(FeltStore.makeBackup(in: starter.mainContext)).mapValues(\.digest)
        }

        var payloads: [String: FeltCloudRecord.Snapshot]?
        let local: [String: LocalVersion]
        if let current = localVersions {
            local = current
        } else {
            let snapshot = try FeltCloudRecord.snapshots(FeltStore.makeBackup(in: context))
            payloads = snapshot
            // Keep only the record versions between passes. Attachments and
            // private text stay out of the idle sync cache.
            local = snapshot.mapValues { LocalVersion(digest: $0.digest, editedAt: $0.record.editedAt) }
            localVersions = local
        }
        let names = Set(local.keys).union(checkpoint.common.keys).union(changes.records.keys)
        var writes: [FeltCloudTransport.Write] = []
        var downloads: [FeltCloudTransport.Remote] = []

        for name in names.sorted() {
            try Task.checkCancellation()
            let here = local[name]
            let changed = changes.records[name]
            let common = checkpoint.common[name]
            let missing = changes.reset || changes.removed.contains(name)
            let there = changed?.digest ?? (missing ? nil : common)
            switch FeltCloudChange.direction(local: here?.digest, localDate: here?.editedAt,
                                             remote: there, remoteDate: changed?.date,
                                             common: common, starter: starterDigests?[name]) {
            case .settled:
                checkpoint.common[name] = there
            case .upload:
                if here != nil && payloads == nil {
                    payloads = try FeltCloudRecord.snapshots(FeltStore.makeBackup(in: context))
                }
                let payload = payloads?[name]
                guard payload?.digest == here?.digest else { throw FeltCloudIssue.conflictingRecord }
                let write = FeltCloudTransport.Write(name: name, original: there, snapshot: payload)
                writes.append(write)
                checkpoint.common[name] = write.digest
            case .download:
                guard let changed else { throw FeltCloudIssue.invalidRecord }
                downloads.append(changed)
                checkpoint.common[name] = there
            }
        }

        let downloaded = try await transport.download(downloads)
        let imports = downloads.map { change in
            let name = change.record.recordID.recordName
            return FeltStore.CloudChange(name: name, before: local[name]?.digest, record: downloaded[name])
        }
        // Validate identity again after potentially long asset fetches and
        // uploads. A new Apple Account must never receive the old journal.
        try await transport.requireAccount(account)
        try await transport.upload(writes, account: account)
        try await transport.requireAccount(account)
        applyingCloud = true
        defer { applyingCloud = false }
        try FeltStore.applyCloudChanges(imports, in: context)
        if !imports.isEmpty { localVersions = nil }

        checkpoint.token = try NSKeyedArchiver.archivedData(withRootObject: changes.token, requiringSecureCoding: true)
        checkpoint.lastSync = .now
        try writeCheckpoint(checkpoint, at: location)
        lastSync = checkpoint.lastSync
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
