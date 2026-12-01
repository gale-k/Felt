import Foundation
import SwiftData

/// A preset can adopt an older or user-created definition. Store that choice so
/// a later rename cannot create a second definition when enabling another group.
@Model
final class TrackingCatalogueBinding {
    private(set) var key = ""
    private(set) var targetID = UUID()

    init(key: String, targetID: UUID) {
        self.key = key
        self.targetID = targetID
    }

    func redirect(to id: UUID) { targetID = id }
}

/// Secondary placements point to the same definition used by the primary
/// group. Observations and analytics continue to use the definition's ID.
@Model
final class ActivityGroupMembership {
    private(set) var definitionID = UUID()
    private(set) var groupID = UUID()

    init(definitionID: UUID, groupID: UUID) {
        self.definitionID = definitionID
        self.groupID = groupID
    }

    func redirect(to id: UUID) { definitionID = id }
}

/// Hide a logging placement without removing its definition or its group
/// membership. The retained membership also preserves privacy classification.
@Model
final class ActivityGroupExclusion {
    private(set) var definitionID = UUID()
    private(set) var groupID = UUID()

    init(definitionID: UUID, groupID: UUID) {
        self.definitionID = definitionID
        self.groupID = groupID
    }
}
