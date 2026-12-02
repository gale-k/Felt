import Foundation

/// Build a read-only index of the current library. Archived groups hide their
/// members from new selection while old observations stay available in summaries.
struct TrackingSelection {
    let kind: TrackingKind
    let available: [TrackingDefinition]
    private let definitions: [UUID: TrackingDefinition]
    private let groups: [String: TrackingGroup]
    private let secondaryGroups: [UUID: Set<String>]
    private let hiddenPrimary: Set<UUID>
    private let catalogueNames: [UUID: [String]]

    init(kind: TrackingKind, definitions: [TrackingDefinition], groups: [TrackingGroup],
         memberships: [ActivityGroupMembership] = [], bindings: [TrackingCatalogueBinding] = [],
         exclusions: [ActivityGroupExclusion] = []) {
        self.kind = kind
        let items = definitions.filter { $0.kind == kind }
        self.definitions = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let byName = Dictionary(groups.filter { $0.kind == kind }.map { ($0.name, $0) },
                                uniquingKeysWith: { first, _ in first })
        self.groups = byName
        let activeByID = Dictionary(byName.values.filter { !$0.isArchived }.map { ($0.id, $0.name) },
                                    uniquingKeysWith: { first, _ in first })
        // Exclusions apply to this placement only, including when one group
        // owns the definition and another surface shares it.
        let excluded = Dictionary(grouping: exclusions, by: \.groupID).mapValues { Set($0.map(\.definitionID)) }
        let hidden = Set(items.compactMap { item -> UUID? in
            guard let group = byName[item.group],
                  group.isArchived || excluded[group.id, default: []].contains(item.id) else { return nil }
            return item.id
        })
        hiddenPrimary = hidden
        var secondary: [UUID: Set<String>] = [:]
        for membership in memberships where !excluded[membership.groupID, default: []].contains(membership.definitionID) {
            if let name = activeByID[membership.groupID] {
                secondary[membership.definitionID, default: []].insert(name)
            }
        }
        secondaryGroups = secondary
        catalogueNames = Dictionary(grouping: bindings, by: \.targetID).mapValues { records in
            records.flatMap { StarterTrackingCatalogue.itemsByKey[$0.key]?.names ?? [] }
        }
        var seen: Set<UUID> = []
        available = items.filter {
            !$0.isArchived && (!hidden.contains($0.id) || secondary[$0.id] != nil)
                && seen.insert($0.id).inserted
        }
    }

    func group(named name: String) -> TrackingGroup? { groups[name] }

    /// Goals consume public observations. Use the same placement rules as Log
    /// so an archived group or disabled catalogue placement is not a repair target.
    static func goalItems(definitions: [TrackingDefinition], groups: [TrackingGroup],
                          memberships: [ActivityGroupMembership], exclusions: [ActivityGroupExclusion],
                          privacy: SensitiveJournalPolicy) -> [TrackingDefinition] {
        let visible = definitions.filter { !$0.isArchived && !privacy.hides($0, unlocked: false) }
        let grouped = TrackingKind.selectableKinds.flatMap { kind in
            TrackingSelection(kind: kind, definitions: visible, groups: groups,
                              memberships: memberships, exclusions: exclusions).available
        }
        return grouped + visible.filter { !TrackingKind.selectableKinds.contains($0.kind) }
    }

    func color(for definition: TrackingDefinition) -> String {
        definition.colorHex.isEmpty ? (groups[definition.group]?.colorHex ?? "") : definition.colorHex
    }

    func option(_ definition: TrackingDefinition) -> TrackingOption {
        TrackingOption(id: definition.id, name: definition.name, icon: definition.icon,
                       colorHex: color(for: definition), fallback: groups[definition.group]?.icon.nonEmpty ?? kind.selectionSymbol)
    }

    func selected(_ content: EntryContent) -> [TrackingOption] {
        // Logging can use the live appearance without writing it into any
        // existing snapshot. Deleted or unavailable definitions still display.
        content.selectionSnapshots(for: kind).map { snapshot in
            definitions[snapshot.id].map(option) ?? snapshot
        }
    }

    func toggle(_ id: UUID, in content: inout EntryContent) {
        if content.removeSelection(id, for: kind) { return }
        guard let definition = definitions[id] else { return }
        let hex = color(for: definition)
        switch kind {
        case .emotion: content.emotions.append(definition.emotionObservation(resolvedColor: hex))
        case .activity: content.activities.append(definition.activityObservation(resolvedColor: hex))
        default: break
        }
    }

    func quickItems(source: SelectionSource, usage: TrackingUsage) -> [TrackingDefinition] {
        let limit = kind == .emotion ? 8 : 6
        let items: [TrackingDefinition]
        switch source {
        case .favourites:
            items = available.filter(\.isFavorite)
        case .recent:
            items = usage.ranked(available, byFrequency: false)
        case .suggested:
            let starters = StarterDefinitions.quickIDs(for: kind).compactMap { id in
                available.first { $0.id == id }
            }
            items = available.filter(\.isFavorite) + usage.ranked(available, byFrequency: true) + starters + available
        case .library:
            return available
        }

        var seen: Set<UUID> = []
        return Array(items.filter { seen.insert($0.id).inserted }.prefix(limit))
    }
}

/// Only recent entries are read by the composer. A pair stores usage count and
/// recency so the inline ranking doesn't depend on names or current appearances.
struct TrackingUsage {
    private var scores: [UUID: (count: Int, rank: Int)] = [:]

    init(entries: [JournalEntry] = []) {
        for (rank, entry) in entries.enumerated() {
            let content = entry.content
            let ids = content.emotions.map(\.id) + content.activities.map(\.id) + content.measurements.map(\.id)
            for id in ids {
                scores[id, default: (0, rank)].count += 1
            }
        }
    }

    func ranked(_ definitions: [TrackingDefinition], byFrequency: Bool) -> [TrackingDefinition] {
        definitions.compactMap { item in scores[item.id].map { (item, $0.count, $0.rank) } }
            .sorted { lhs, rhs in
                if byFrequency && lhs.1 != rhs.1 { return lhs.1 > rhs.1 }
                if lhs.2 != rhs.2 { return lhs.2 < rhs.2 }
                return lhs.0.sortOrder < rhs.0.sortOrder
            }
            .map(\.0)
    }
}

extension EntryContent {
    func selectionIDs(for kind: TrackingKind) -> Set<UUID> {
        Set(kind == .emotion ? emotions.map(\.id) : activities.map(\.id))
    }

    fileprivate func selectionSnapshots(for kind: TrackingKind) -> [TrackingOption] {
        switch kind {
        case .emotion:
            emotions.map { .init(id: $0.id, name: $0.name, icon: $0.icon, colorHex: $0.colorHex, fallback: kind.selectionSymbol) }
        case .activity:
            activities.map { .init(id: $0.id, name: $0.name, icon: $0.icon, colorHex: $0.colorHex, fallback: kind.selectionSymbol) }
        default:
            []
        }
    }

    @discardableResult
    mutating func removeSelection(_ id: UUID, for kind: TrackingKind) -> Bool {
        switch kind {
        case .emotion:
            guard let index = emotions.firstIndex(where: { $0.id == id }) else { return false }
            emotions.remove(at: index)
            return true
        case .activity:
            guard let index = activities.firstIndex(where: { $0.id == id }) else { return false }
            activities.remove(at: index)
            return true
        default:
            return false
        }
    }
}

extension TrackingKind {
    static let selectableKinds: [Self] = [.emotion, .activity]

    var selectionTitle: String { self == .emotion ? "Emotions" : "Activities" }
    var selectionSymbol: String { self == .emotion ? "heart" : "circle.grid.2x2" }
}

private extension String {
    var nonEmpty: String? { isEmpty ? nil : self }
}

struct LoggingSection: Identifiable {
    let id: String
    let title: String
    let icon: String
    let groupName: String
    let items: [TrackingDefinition]
}

extension TrackingSelection {
    func loggingSections(matching query: String) -> [LoggingSection] {
        var byGroup: [String: [TrackingDefinition]] = [:]
        for item in available {
            // Build the shared placements in library order. A definition can
            // appear twice on screen and still only exist once in the draft.
            if !hiddenPrimary.contains(item.id) { byGroup[item.group, default: []].append(item) }
            for group in secondaryGroups[item.id, default: []] where group != item.group {
                byGroup[group, default: []].append(item)
            }
        }
        let names = Set(byGroup.keys).union(groups.values.compactMap { group in
            // Empty legacy groups stay in management. A newly created group
            // can be filled straight from its heading.
            guard !group.isArchived,
                  !StarterDefinitions.groups.contains(where: { $0.id == group.id }) else { return nil }
            return group.name
        })
        return names.sorted { left, right in
            let lhs = groups[left]?.sortOrder ?? .max
            let rhs = groups[right]?.sortOrder ?? .max
            if lhs != rhs { return lhs < rhs }
            if left.isEmpty { return false }
            if right.isEmpty { return true }
            return left.localizedStandardCompare(right) == .orderedAscending
        }.compactMap { name in
            let title = name.isEmpty ? "Ungrouped" : name
            let items = matching(byGroup[name, default: []], query: title.localizedStandardContains(query) ? "" : query)
            guard query.isEmpty || !items.isEmpty else { return nil }
            let group = groups[name]
            return LoggingSection(id: group?.id.uuidString ?? "\(kind.rawValue).\(name)",
                                  title: title, icon: group?.icon ?? "", groupName: name, items: items)
        }
    }

    func matching(_ items: [TrackingDefinition], query: String) -> [TrackingDefinition] {
        guard !query.isEmpty else { return items }
        return items.filter { item in
            (GroupedLoggingStarters.names(matching: item.name) + catalogueNames[item.id, default: []])
                .contains { $0.localizedStandardContains(query) }
                || item.group.localizedStandardContains(query)
        }
    }
}
