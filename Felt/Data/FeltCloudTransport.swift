import CloudKit
import Foundation

enum FeltCloudIssue: LocalizedError {
    case accountUnavailable, accountChanged, conflictingRecord, invalidRecord, unsupportedRecordVersion, missingSyncState

    var errorDescription: String? {
        switch self {
        case .accountUnavailable: "Sign in to iCloud and allow Felt to use it on this device."
        case .accountChanged: "Felt is paused because this device is signed into a different iCloud account."
        case .conflictingRecord: "A newer change arrived. Felt will retry automatically."
        case .invalidRecord: "Felt couldn’t read a record from iCloud. Your local data is still available."
        case .unsupportedRecordVersion: "Update Felt to continue syncing these records. Your local data is still available."
        case .missingSyncState: "Felt couldn’t read its saved iCloud connection."
        }
    }
}

/// A private zone contains small change descriptors and an asset per live
/// record. Pulling descriptors never downloads unchanged attachments.
struct FeltCloudTransport {
    static let containerID = "iCloud.com.galek.felt"
    private static let recordType = "FeltSyncItem"
    private let zone = CKRecordZone(zoneName: "FeltJournal")
    private let container = CKContainer(identifier: Self.containerID)
    private var database: CKDatabase { container.privateCloudDatabase }

    struct Remote {
        let record: CKRecord
        let digest: String
        let version: Int
        var name: String { record.recordID.recordName }
        var date: Date? { record.encryptedValues["editedAt"] as? Date }
        var downloadBytes: Int {
            if digest == FeltCloudChange.deleted { return 0 }
            return (record["bytes"] as? NSNumber)?.intValue ?? 32 * 1024 * 1024
        }
    }

    struct Changes {
        let records: [String: Remote]
        let removed: Set<String>
        let token: CKServerChangeToken
        let reset: Bool
    }

    struct Write {
        let name: String
        let original: String?
        let snapshot: FeltCloudRecord.Snapshot?
        let originalChangeTag: String?
        var digest: String { snapshot?.digest ?? FeltCloudChange.deleted }
        // Tombstones must also be protected from older writers.
        var version: Int { name.hasPrefix("habit-") ? FeltCloudRecord.protectedHabitVersion : 1 }
    }

    func account() async throws -> String {
        switch try await container.accountStatus() {
        case .available: return try await container.userRecordID().recordName
        case .noAccount, .restricted: throw FeltCloudIssue.accountUnavailable
        default: throw CKError(.serviceUnavailable)
        }
    }

    func requireAccount(_ expected: String) async throws {
        try Task.checkCancellation()
        guard try await account() == expected else { throw FeltCloudIssue.accountChanged }
        // A sign-out or an explicit stop can cancel while CloudKit checks identity.
        try Task.checkCancellation()
    }

    func changes(since token: CKServerChangeToken?, account: String) async throws -> Changes {
        do {
            return try await fetchChanges(since: token)
        } catch let error as CKError where error.code == .changeTokenExpired {
            return try await fetchChanges(since: nil)
        } catch let error as CKError where error.code == .zoneNotFound || error.code == .userDeletedZone {
            try await requireAccount(account)
            _ = try await database.save(zone)
            return try await fetchChanges(since: nil)
        }
    }

    private func fetchChanges(since token: CKServerChangeToken?) async throws -> Changes {
        var next = token
        var rows: [String: Remote] = [:]
        var removed: Set<String> = []
        while true {
            try Task.checkCancellation()
            let result = try await database.recordZoneChanges(inZoneWith: zone.zoneID, since: next,
                                                               desiredKeys: ["digest", "editedAt", "version", "bytes"])
            for (id, result) in result.modificationResultsByID {
                let record = try result.get().record
                guard record.recordType == Self.recordType else { continue }
                rows[id.recordName] = try metadata(record)
                removed.remove(id.recordName)
            }
            for deletion in result.deletions where deletion.recordType == Self.recordType {
                rows[deletion.recordID.recordName] = nil
                removed.insert(deletion.recordID.recordName)
            }
            guard result.moreComing else {
                return Changes(records: rows, removed: removed, token: result.changeToken, reset: token == nil)
            }
            next = result.changeToken
        }
    }

    /// The coordinator consumes this batch and releases its records before
    /// requesting another. Tombstones need no CloudKit asset.
    func downloadBatch(_ changes: [Remote]) async throws -> [String: FeltCloudRecord] {
        let live = changes.filter { $0.digest != FeltCloudChange.deleted }
        guard !live.isEmpty else { return [:] }
        try Task.checkCancellation()
        let records = try await database.records(for: live.map { $0.record.recordID })
        var decoded: [String: FeltCloudRecord] = [:]
        for remote in live {
            try Task.checkCancellation()
            let id = remote.record.recordID
            guard let result = records[id] else { throw FeltCloudIssue.invalidRecord }
            let record = try result.get()
            guard try metadata(record).digest == remote.digest else { throw FeltCloudIssue.conflictingRecord }
            guard let url = (record["payload"] as? CKAsset)?.fileURL else { throw FeltCloudIssue.invalidRecord }
            let bytes = try Data(contentsOf: url, options: .mappedIfSafe)
            guard FeltCloudRecord.digest(bytes) == remote.digest,
                  let row = try? JSONDecoder().decode(FeltCloudRecord.self, from: bytes),
                  row.name == id.recordName, row.wireVersion == remote.version else { throw FeltCloudIssue.invalidRecord }
            decoded[id.recordName] = row
        }
        return decoded
    }

    func upload(_ writes: [Write], account: String) async throws {
        for batch in Self.batches(writes, bytes: { $0.snapshot?.bytes.count ?? 0 }) {
            try await uploadBatch(batch, account: account)
        }
    }

    static func batches<Item>(_ items: [Item], bytes: (Item) -> Int) -> [ArraySlice<Item>] {
        // Bound each CloudKit operation by record count and asset bytes.
        var batches: [ArraySlice<Item>] = []
        var offset = 0
        while offset < items.count {
            var end = offset
            var total = 0
            let limit = 32 * 1024 * 1024
            while end < items.count && end - offset < 36 {
                let size = min(limit, max(0, bytes(items[end])))
                if end > offset && total + size > limit { break }
                total += size
                end += 1
            }
            batches.append(items[offset..<end])
            offset = end
        }
        return batches
    }

    private func uploadBatch(_ writes: ArraySlice<Write>, account: String) async throws {
        try await requireAccount(account)
        let ids = writes.map { CKRecord.ID(recordName: $0.name, zoneID: zone.zoneID) }
        let existing = try await database.records(for: ids)
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: directory) }

        var records: [CKRecord] = []
        for (id, write) in zip(ids, writes) {
            guard let lookup = existing[id] else { throw FeltCloudIssue.invalidRecord }
            let record: CKRecord
            switch lookup {
            case .success(let previous):
                // A late edit must go through the merge policy before we can overwrite it.
                guard try metadata(previous).digest == write.original,
                      write.originalChangeTag == nil || previous.recordChangeTag == write.originalChangeTag else {
                    throw FeltCloudIssue.conflictingRecord
                }
                record = previous
            case .failure(let error):
                guard (error as? CKError)?.code == .unknownItem else { throw error }
                guard write.original == nil else { throw FeltCloudIssue.conflictingRecord }
                record = CKRecord(recordType: Self.recordType, recordID: id)
            }
            record["version"] = write.version as NSNumber
            record["bytes"] = (write.snapshot?.bytes.count ?? 0) as NSNumber
            record.encryptedValues["digest"] = write.digest as NSString
            record.encryptedValues.setObject(write.snapshot?.record.editedAt as NSDate?, forKey: "editedAt")
            if let snapshot = write.snapshot {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                let url = directory.appending(path: UUID().uuidString)
                #if os(iOS)
                try snapshot.bytes.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
                #else
                try snapshot.bytes.write(to: url, options: .atomic)
                #endif
                record["payload"] = CKAsset(fileURL: url)
            } else {
                // Keep a tombstone so an offline device cannot reintroduce an old copy.
                record.setObject(nil, forKey: "payload")
            }
            records.append(record)
        }

        try await requireAccount(account)
        let result = try await database.modifyRecords(saving: records, deleting: [],
                                                      savePolicy: .ifServerRecordUnchanged, atomically: false)
        for record in records {
            guard let saved = result.saveResults[record.recordID] else { throw FeltCloudIssue.invalidRecord }
            _ = try saved.get()
        }
    }

    private func metadata(_ record: CKRecord) throws -> Remote {
        guard let version = (record["version"] as? NSNumber)?.intValue else { throw FeltCloudIssue.invalidRecord }
        let isHabit = record.recordID.recordName.hasPrefix("habit-")
        guard version == 1 || (isHabit && version == FeltCloudRecord.protectedHabitVersion) else {
            throw FeltCloudIssue.unsupportedRecordVersion
        }
        guard let digest = record.encryptedValues["digest"] as? String else { throw FeltCloudIssue.invalidRecord }
        return Remote(record: record, digest: digest, version: version)
    }
}
