import Foundation
import SwiftData

/// A group owns library presentation. Existing definitions refer to its name within
/// their kind, so a rename updates current definitions in the same transaction.
@Model
final class TrackingGroup {
    private(set) var id: UUID = UUID()
    private var kindValue = TrackingKind.emotion.rawValue
    private(set) var name = ""
    private(set) var icon = ""
    private(set) var colorHex = ""
    private(set) var sortOrder = 0
    private(set) var isArchived = false

    var kind: TrackingKind { TrackingKind(rawValue: kindValue) ?? .emotion }

    var content: TrackingGroupContent {
        TrackingGroupContent(name: name, icon: icon, colorHex: colorHex, sortOrder: sortOrder, isArchived: isArchived)
    }

    init(id: UUID = UUID(), kind: TrackingKind, content: TrackingGroupContent) {
        self.id = id
        kindValue = kind.rawValue
        apply(content)
    }

    func apply(_ content: TrackingGroupContent) {
        name = content.name
        icon = content.icon
        colorHex = content.colorHex
        sortOrder = content.sortOrder
        isArchived = content.isArchived
    }
}

struct TrackingGroupContent: Codable, Equatable {
    var name = ""
    var icon = ""
    var colorHex = ""
    var sortOrder = 0
    var isArchived = false
}
