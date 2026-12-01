import Foundation
import SwiftData

/// Group privacy has its own additive record so earlier schemas remain readable.
@Model
final class SensitiveGroupPreference {
    private(set) var groupID = UUID()
    private(set) var isSensitive = false
    private(set) var concealsLogging = false

    init(groupID: UUID, isSensitive: Bool, concealsLogging: Bool) {
        self.groupID = groupID
        apply(isSensitive: isSensitive, concealsLogging: concealsLogging)
    }

    func apply(isSensitive: Bool, concealsLogging: Bool) {
        self.isSensitive = isSensitive
        self.concealsLogging = isSensitive && concealsLogging
    }
}

/// One policy guards previews, histories and outbound surfaces. Excluding the
/// entire entry protects free text, attachments, and metadata that may refer to it.
struct SensitiveJournalPolicy {
    enum Surface {
        case journal, statistics, calendar, widget, notification, memory, sharedReport, export

        var isPrivateView: Bool {
            self == .journal || self == .statistics || self == .calendar
        }
    }

    private let sensitiveGroups: Set<UUID>
    private let sensitiveNames: Set<String>
    private let concealedGroups: Set<UUID>
    private let sensitiveActivities: Set<UUID>
    private let concealedActivities: Set<UUID>
    private let sensitiveMeasurements: Set<UUID>
    private let sensitiveMeasurementNames: Set<String>
    private let sexIDs: Set<UUID>

    init(groups: [TrackingGroup] = [], definitions: [TrackingDefinition] = [],
         bindings: [TrackingCatalogueBinding] = [], memberships: [ActivityGroupMembership] = [],
         preferences: [SensitiveGroupPreference] = []) {
        let presetGroupKeys = Set(StarterTrackingCatalogue.bundled.groups
            .filter { $0.sensitiveByDefault == true }.map(\.bindingKey))
        let presetGroupIDs = Set(presetGroupKeys.map(StarterTrackingCatalogue.id(for:)))
            .union(bindings.filter { presetGroupKeys.contains($0.key) }.map(\.targetID))
        let privatePresets = StarterTrackingCatalogue.bundled.items.filter { $0.privateMeasurement == true }
        let measurementKeys = Set(privatePresets.map(\.key))
        let measurementNames = Set(privatePresets.flatMap(\.names).map(StarterTrackingCatalogue.normalize))
        let measuredIDs = Set(privatePresets.map(\.id))
            .union(bindings.filter { measurementKeys.contains($0.key) }.map(\.targetID))
            .union(definitions.filter { $0.kind == .measurement && measurementNames.contains(StarterTrackingCatalogue.normalize($0.name)) }.map(\.id))
        let groupOverrides = Dictionary(grouping: preferences, by: \.groupID)

        let activityGroups = groups.filter { $0.kind == .activity }
        let marked = activityGroups.filter { group in
            if let overrides = groupOverrides[group.id] { return overrides.contains(where: \.isSensitive) }
            return presetGroupIDs.contains(group.id)
        }
        let hidden = Set(marked.filter { groupOverrides[$0.id]?.contains(where: \.concealsLogging) == true }.map(\.id))
        let markedIDs = Set(marked.map(\.id))
        let names = Set(marked.map(\.name))
        let hiddenNames = Set(marked.filter { hidden.contains($0.id) }.map(\.name))

        sensitiveGroups = markedIDs
        sensitiveNames = names
        concealedGroups = hidden
        sensitiveActivities = Set(definitions.filter { $0.kind == .activity && names.contains($0.group) }.map(\.id))
            .union(memberships.filter { markedIDs.contains($0.groupID) }.map(\.definitionID))
        concealedActivities = Set(definitions.filter { $0.kind == .activity && hiddenNames.contains($0.group) }.map(\.id))
            .union(memberships.filter { hidden.contains($0.groupID) }.map(\.definitionID))
        sensitiveMeasurements = measuredIDs
        sensitiveMeasurementNames = measurementNames
        sexIDs = Set(bindings.filter { $0.key == "activity.sex" }.map(\.targetID))
            .union([StarterTrackingCatalogue.id(for: "activity.sex")])
    }

    var hasConcealedGroups: Bool { !concealedGroups.isEmpty }
    func isSensitive(groupID: UUID) -> Bool { sensitiveGroups.contains(groupID) }
    func isSensitive(groupName: String) -> Bool { sensitiveNames.contains(groupName) }
    func conceals(groupID: UUID) -> Bool { concealedGroups.contains(groupID) }

    func canSendSexualActivity(_ content: EntryContent) -> Bool {
        content.activities.contains { sexIDs.contains($0.id) || StarterTrackingCatalogue.normalize($0.name) == "sex" }
    }

    func hides(_ definition: TrackingDefinition, unlocked: Bool, showConcealed: Bool = false) -> Bool {
        switch definition.kind {
        case .activity:
            return (!unlocked && sensitiveActivities.contains(definition.id))
                || (!showConcealed && concealedActivities.contains(definition.id))
        case .measurement:
            return !unlocked && sensitiveMeasurements.contains(definition.id)
        default: return false
        }
    }

    func containsSensitiveContent(_ content: EntryContent) -> Bool {
        content.isPrivate == true
            || content.activities.contains { sensitiveActivities.contains($0.id) || sensitiveNames.contains($0.group) }
            || content.measurements.contains {
                sensitiveMeasurements.contains($0.id) || sensitiveMeasurementNames.contains(StarterTrackingCatalogue.normalize($0.name))
            }
    }

    func allows(_ content: EntryContent, on surface: Surface, unlocked: Bool = false, readable: Bool = true) -> Bool {
        if surface.isPrivateView && unlocked { return true }
        return readable && !containsSensitiveContent(content)
    }

    @MainActor
    static func load(in context: ModelContext) throws -> Self {
        try Self(groups: context.fetch(FetchDescriptor<TrackingGroup>()),
                 definitions: context.fetch(FetchDescriptor<TrackingDefinition>()),
                 bindings: context.fetch(FetchDescriptor<TrackingCatalogueBinding>()),
                 memberships: context.fetch(FetchDescriptor<ActivityGroupMembership>()),
                 preferences: context.fetch(FetchDescriptor<SensitiveGroupPreference>()))
    }

    @MainActor
    func sealExistingEntries(in context: ModelContext, including previous: Self? = nil) throws {
        for entry in try context.fetch(FetchDescriptor<JournalEntry>()) where entry.historyIsReadable {
            let content = entry.content
            if content.isPrivate != true && (containsSensitiveContent(content) || previous?.containsSensitiveContent(content) == true) {
                try entry.sealAsPrivate()
            }
        }
    }

    /// Use both policies in the library transaction. Moving an existing item
    /// can make its old history sensitive or remove the only reason it was hidden.
    @MainActor
    static func preserveHistory(in context: ModelContext, while changingLibrary: () throws -> Void) throws {
        let previous = try load(in: context)
        try changingLibrary()
        let updated = try load(in: context)
        guard previous.sensitiveNames != updated.sensitiveNames || previous.sensitiveActivities != updated.sensitiveActivities
                || previous.sensitiveMeasurements != updated.sensitiveMeasurements else { return }
        try updated.sealExistingEntries(in: context, including: previous)
    }
}

extension FeltStore {
    static func updateGroupPrivacy(_ groupID: UUID, sensitive: Bool, concealed: Bool, in context: ModelContext) throws {
        let query = FetchDescriptor<SensitiveGroupPreference>(predicate: #Predicate { $0.groupID == groupID })
        try commit(in: context) {
            if !sensitive {
                // Protect entries from builds that hid the history without sealing it.
                let previous = try SensitiveJournalPolicy.load(in: context)
                if previous.isSensitive(groupID: groupID) { try previous.sealExistingEntries(in: context) }
            }
            let existing = try context.fetch(query)
            if existing.isEmpty {
                context.insert(SensitiveGroupPreference(groupID: groupID, isSensitive: sensitive, concealsLogging: concealed))
            } else {
                for preference in existing { preference.apply(isSensitive: sensitive, concealsLogging: concealed) }
            }
            if sensitive { try SensitiveJournalPolicy.load(in: context).sealExistingEntries(in: context) }
        }
    }
}
