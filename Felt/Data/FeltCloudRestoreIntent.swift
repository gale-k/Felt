import SwiftData

/// Local sync metadata committed with a restored row. It stays off CloudKit
/// and out of portable backups so a normal stale copy cannot cancel a deletion.
@Model
final class FeltCloudRestoreIntent {
    private(set) var recordName = ""
    private var attemptedTag: String?

    init(recordName: String) {
        self.recordName = recordName
    }

    func direction(againstDeletionTag tag: String) -> FeltCloudChange.Direction {
        // An interrupted upload may retry the same tombstone. A new tag
        // represents another deletion and must survive the restore retry.
        attemptedTag == nil || attemptedTag == tag ? .upload : .download
    }

    func beginReconciliation(deletionTag: String?) {
        if attemptedTag == nil { attemptedTag = deletionTag ?? "" }
    }
}
