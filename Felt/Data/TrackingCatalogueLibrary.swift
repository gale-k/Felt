import Foundation
import SwiftData

/// An index used by both the picker and its save transaction. Exact persisted
/// bindings take precedence over the name of any later custom definition.
struct TrackingCatalogueLibrary {
    private var definitions: [UUID: TrackingDefinition]
    private var definitionsByName: [TrackingKind: [String: [TrackingDefinition]]]
    private var groups: [UUID: TrackingGroup]
    private var bindings: [String: UUID]
    private var placements: [UUID: Set<UUID>]
    private let excluded: [UUID: Set<UUID>]

    init(definitions: [TrackingDefinition], groups: [TrackingGroup],
         bindings: [TrackingCatalogueBinding], memberships: [ActivityGroupMembership],
         exclusions: [ActivityGroupExclusion] = []) {
        self.definitions = Dictionary(definitions.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        definitionsByName = Dictionary(grouping: definitions, by: \.kind).mapValues { items in
            Dictionary(grouping: items, by: { StarterTrackingCatalogue.normalize($0.name) })
        }
        self.groups = Dictionary(groups.filter { $0.kind == .activity }.map { ($0.id, $0) },
                                 uniquingKeysWith: { first, _ in first })
        self.bindings = Dictionary(bindings.sorted { $0.targetID.uuidString < $1.targetID.uuidString }
            .map { ($0.key, $0.targetID) }, uniquingKeysWith: { first, _ in first })
        placements = Dictionary(grouping: memberships, by: \.groupID).mapValues { Set($0.map(\.definitionID)) }
        excluded = Dictionary(grouping: exclusions, by: \.groupID).mapValues { Set($0.map(\.definitionID)) }
    }

    func definition(for item: StarterTrackingCatalogue.Item) -> TrackingDefinition? {
        let candidates = [bindings[item.key], item.id].compactMap { $0 }
            + StarterTrackingCatalogue.legacyIDs[item.key, default: []]
        if let existing = candidates.lazy.compactMap({ definitions[$0] }).first { return existing }
        return item.names.lazy.flatMap { name in
            definitionsByName[item.kind]?[StarterTrackingCatalogue.normalize(name)] ?? []
        }.min { lhs, rhs in
            if lhs.isArchived != rhs.isArchived { return !lhs.isArchived }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }

    fileprivate func hasOtherDefinition(named name: String, kind: TrackingKind, besides id: UUID) -> Bool {
        definitionsByName[kind]?[StarterTrackingCatalogue.normalize(name)]?.contains { $0.id != id } == true
    }

    func group(for preset: StarterTrackingCatalogue.Group) -> TrackingGroup? {
        let candidates = [bindings[preset.bindingKey], preset.id, StarterTrackingCatalogue.legacyGroupIDs[preset.name]]
        if let existing = candidates.compactMap({ $0.flatMap { groups[$0] } }).first { return existing }
        return groups.values.filter {
            StarterTrackingCatalogue.normalize($0.name) == StarterTrackingCatalogue.normalize(preset.name)
        }.min { $0.id.uuidString < $1.id.uuidString }
    }

    func isEnabled(_ item: StarterTrackingCatalogue.Item, in preset: StarterTrackingCatalogue.Group) -> Bool {
        guard let item = definition(for: item), let group = group(for: preset),
              !item.isArchived, !group.isArchived, !excluded[group.id, default: []].contains(item.id) else { return false }
        return item.group == group.name || placements[group.id, default: []].contains(item.id)
    }

    // The public preset remains discoverable, while the person's choices
    // use the same lock on the catalogue row and the detail screen.
    func canShowSelections(in preset: StarterTrackingCatalogue.Group, privacy: SensitiveJournalPolicy, unlocked: Bool) -> Bool {
        if unlocked { return true }
        if let group = group(for: preset) { return !privacy.isSensitive(groupID: group.id) }
        return preset.sensitiveByDefault != true
    }

    // Cache freshly inserted records inside the transaction; another group
    // in the same import can then link to them without another database read.
    fileprivate mutating func include(_ definition: TrackingDefinition) {
        definitions[definition.id] = definition
        definitionsByName[definition.kind, default: [:]][StarterTrackingCatalogue.normalize(definition.name), default: []]
            .append(definition)
    }

    fileprivate mutating func include(_ group: TrackingGroup) {
        groups[group.id] = group
    }

    fileprivate mutating func bind(_ key: String, to id: UUID, in context: ModelContext) {
        guard bindings[key] == nil else { return }
        bindings[key] = id
        context.insert(TrackingCatalogueBinding(key: key, targetID: id))
    }

    fileprivate mutating func addPlacement(of item: TrackingDefinition, in group: TrackingGroup, context: ModelContext) {
        guard item.group != group.name, placements[group.id, default: []].insert(item.id).inserted else { return }
        context.insert(ActivityGroupMembership(definitionID: item.id, groupID: group.id))
    }
}

extension FeltStore {
    /// Apply the baseline within the existing seed transaction. Optional
    /// groups stay in the catalogue until someone explicitly enables them.
    static func seedTrackingCatalogue(in context: ModelContext) throws {
        var installer = try TrackingCatalogueInstaller(context: context)
        for group in StarterTrackingCatalogue.bundled.groups where group.enabledByDefault {
            installer.enable(group, items: StarterTrackingCatalogue.items(in: group), restoring: false)
        }
        for item in StarterTrackingCatalogue.bundled.items where item.kind != .activity && item.privateMeasurement != true {
            _ = installer.definition(for: item, group: nil, restoring: false)
        }
    }

    /// Store only the changed tiles, preserving the other placements and the
    /// definition behind any current draft or recorded activity.
    static func enableCatalogueGroup(_ preset: StarterTrackingCatalogue.Group, itemIDs: Set<UUID>,
                                     disabling disabledIDs: Set<UUID> = [], in context: ModelContext) throws {
        let items = StarterTrackingCatalogue.items(in: preset).filter { itemIDs.contains($0.id) }
        let disabled = StarterTrackingCatalogue.items(in: preset).filter { disabledIDs.contains($0.id) && !itemIDs.contains($0.id) }
        guard !items.isEmpty || !disabled.isEmpty else { return }
        var installer = try TrackingCatalogueInstaller(context: context)
        try commit(in: context) {
            if !items.isEmpty {
                try SensitiveJournalPolicy.preserveHistory(in: context) {
                    installer.enable(preset, items: items, restoring: true)
                }
            }
            guard let group = installer.library.group(for: preset) else { return }
            let groupID = group.id
            let exclusions = try context.fetch(FetchDescriptor<ActivityGroupExclusion>(predicate: #Predicate { $0.groupID == groupID }))
            let enabled = Set(items.compactMap { installer.library.definition(for: $0)?.id })
            var excluded = Set(exclusions.map(\.definitionID))
            for record in exclusions where enabled.contains(record.definitionID) { context.delete(record) }
            for item in disabled where installer.library.isEnabled(item, in: preset) {
                guard let definition = installer.library.definition(for: item), !enabled.contains(definition.id),
                      excluded.insert(definition.id).inserted else { continue }
                context.insert(ActivityGroupExclusion(definitionID: definition.id, groupID: groupID))
            }
        }
    }

    static func seedPrivateMeasurements(in context: ModelContext) throws {
        var installer = try TrackingCatalogueInstaller(context: context)
        for item in StarterTrackingCatalogue.bundled.items where item.privateMeasurement == true {
            _ = installer.definition(for: item, group: nil, restoring: false)
        }
    }

    /// Upgrade existing placements as well as the catalogue used for new imports.
    /// Definitions and historical observations keep their original identities.
    static func consolidateStarterGroups(in context: ModelContext) throws {
        var installer = try TrackingCatalogueInstaller(context: context)
        let definitions = try context.fetch(FetchDescriptor<TrackingDefinition>()).filter { $0.kind == .activity }
        let groups = try context.fetch(FetchDescriptor<TrackingGroup>()).filter { $0.kind == .activity }
        let memberships = try context.fetch(FetchDescriptor<ActivityGroupMembership>())
        let privacy = try SensitiveJournalPolicy.load(in: context)
        let presets = Dictionary(uniqueKeysWithValues: StarterTrackingCatalogue.bundled.groups.map { ($0.key, $0) })
        let retiredNames: Set<String> = ["Travel and places", "Environment", "Exercise", "Physical wellbeing",
                                         "Entertainment", "Food and drinks", "Work and education"]
        let starters = StarterDefinitions.groups.filter { $0.kind == .activity && retiredNames.contains($0.content.name) }
        let legacyGroups = groups.filter { group in
            starters.contains { $0.id == group.id && $0.content.name == group.name
                && $0.content.icon == group.icon && $0.content.colorHex == group.colorHex }
                && !privacy.isSensitive(groupID: group.id)
        }

        // Stock items from the combined travel and weather sections were already
        // available to log. Carry those forward without enabling all optional presets.
        let destinations = [("activity.home", "places"), ("activity.travelling", "travel"), ("activity.holiday", "travel"),
                            ("activity.sunshine", "weather"), ("activity.rain", "weather"), ("activity.cold-weather", "weather"),
                            ("activity.time-outdoors", "better-me")]
        for (key, destination) in destinations {
            guard let item = presetDefinition(key, in: installer.library), !item.isArchived,
                  let preset = presets[destination],
                  let prior = legacyGroups.first(where: { $0.name == item.group && !$0.isArchived }),
                  prior.name == "Travel and places" || prior.name == "Environment",
                  StarterTrackingCatalogue.legacyIDs[key, default: []].contains(item.id) else { continue }
            installer.move(item, to: preset)
        }

        // Original stores seeded University twice. Prefer the current catalogue
        // binding and keep a separately customised old definition editable.
        let oldUniversityID = StarterDefinitions.identifier(3, 1101)
        if let old = definitions.first(where: { $0.id == oldUniversityID && !$0.isArchived }),
           legacyGroups.contains(where: { $0.name == old.group && !$0.isArchived }),
           old.group == "Travel and places", old.name == "University",
           ["mappin.circle.fill", "location"].contains(old.icon), old.colorHex.isEmpty,
           let university = presetDefinition("activity.university", in: installer.library) {
            if old.id != university.id {
                try retireDuplicateForLogging(old, into: university, in: context)
            } else if let productivity = presets["productivity"] {
                installer.move(old, to: productivity)
            }
        }

        if let preset = presets["places"], let places = installer.library.group(for: preset),
           !privacy.isSensitive(groupID: places.id), let travel = presets["travel"] {
            let travelKeys = ["activity.travelling", "activity.holiday", "activity.public-transport"]
            let obsoleteIDs = Set((travelKeys + ["activity.work", "activity.university"])
                .compactMap { presetDefinition($0, in: installer.library)?.id })
            let links = memberships.filter { $0.groupID == places.id && obsoleteIDs.contains($0.definitionID) }
            let linkedIDs = Set(links.map(\.definitionID))
            for key in travelKeys {
                guard let item = presetDefinition(key, in: installer.library) else { continue }
                // Optional groups added in the previous version could make Places
                // the primary home of Public transport. Carry its archive state across.
                if item.group == places.name {
                    installer.move(item, to: travel, initiallyArchived: places.isArchived)
                } else if linkedIDs.contains(item.id), !places.isArchived, !item.isArchived {
                    let group = installer.group(for: travel)
                    installer.library.addPlacement(of: item, in: group, context: context)
                }
            }
            for link in links { context.delete(link) }
        }

        // Older empty sections remain restorable in management. A legacy
        // section with personal items, links or appearance stays as configured.
        let activeNames = Set(definitions.filter { !$0.isArchived }.map(\.group))
        let activeIDs = Set(definitions.filter { !$0.isArchived }.map(\.id))
        let linkedGroups = Set(memberships.filter { activeIDs.contains($0.definitionID) }.map(\.groupID))
        for group in legacyGroups where !group.isArchived && !activeNames.contains(group.name) && !linkedGroups.contains(group.id) {
            var content = group.content
            content.isArchived = true
            group.apply(content)
        }
    }

    private static func presetDefinition(_ key: String, in library: TrackingCatalogueLibrary) -> TrackingDefinition? {
        StarterTrackingCatalogue.itemsByKey[key].flatMap { library.definition(for: $0) }
    }
}

private struct TrackingCatalogueInstaller {
    let context: ModelContext
    var library: TrackingCatalogueLibrary
    var nextDefinitionOrder: [TrackingKind: Int]
    var nextGroupOrder: Int

    init(context: ModelContext) throws {
        self.context = context
        let definitions = try context.fetch(FetchDescriptor<TrackingDefinition>())
        let groups = try context.fetch(FetchDescriptor<TrackingGroup>())
        library = try TrackingCatalogueLibrary(definitions: definitions, groups: groups,
            bindings: context.fetch(FetchDescriptor<TrackingCatalogueBinding>()),
            memberships: context.fetch(FetchDescriptor<ActivityGroupMembership>()),
            exclusions: context.fetch(FetchDescriptor<ActivityGroupExclusion>()))
        nextDefinitionOrder = Dictionary(grouping: definitions, by: \.kind)
            .mapValues { ($0.map(\.sortOrder).max() ?? -1) + 1 }
        nextGroupOrder = (groups.filter { $0.kind == .activity }.map(\.sortOrder).max() ?? -1) + 1
    }

    mutating func group(for preset: StarterTrackingCatalogue.Group, initiallyArchived: Bool = false) -> TrackingGroup {
        let group = library.group(for: preset) ?? TrackingGroup(id: preset.id, kind: .activity,
            content: .init(name: preset.name, icon: preset.icon, colorHex: preset.color, sortOrder: nextGroupOrder,
                           isArchived: initiallyArchived))
        if group.modelContext == nil {
            context.insert(group)
            library.include(group)
            nextGroupOrder += 1
        }
        library.bind(preset.bindingKey, to: group.id, in: context)
        return group
    }

    mutating func move(_ item: TrackingDefinition, to preset: StarterTrackingCatalogue.Group, initiallyArchived: Bool = false) {
        let group = group(for: preset, initiallyArchived: initiallyArchived)
        var content = item.content
        content.group = group.name
        item.apply(content)
    }

    mutating func enable(_ preset: StarterTrackingCatalogue.Group, items: [StarterTrackingCatalogue.Item], restoring: Bool) {
        let group = group(for: preset)
        if restoring, group.isArchived {
            var content = group.content
            content.isArchived = false
            group.apply(content)
        }
        for item in items {
            let activity = definition(for: item, group: group, restoring: restoring)
            library.addPlacement(of: activity, in: group, context: context)
        }
    }

    mutating func definition(for item: StarterTrackingCatalogue.Item, group: TrackingGroup?,
                             restoring: Bool) -> TrackingDefinition {
        let definition: TrackingDefinition
        if let existing = library.definition(for: item) {
            definition = existing
            var content = existing.content
            // Only the legacy stock sleep label changes. The UUID and every
            // observation retain their original identity, icon and history.
            let renameSleep = item.key == "activity.bad-sleep" && existing.id == StarterDefinitions.identifier(3, 201)
                && existing.name == "Poor sleep" && existing.icon == "moon.zzz.fill"
                && existing.group == "Sleep" && existing.colorHex.isEmpty
                && !library.hasOtherDefinition(named: item.name, kind: item.kind, besides: existing.id)
            if renameSleep { content.name = item.name }
            if restoring { content.isArchived = false }
            if renameSleep || content.isArchived != existing.isArchived { existing.apply(content) }
        } else {
            var order = nextDefinitionOrder[item.kind, default: 0]
            nextDefinitionOrder[item.kind] = order + 1
            if item.key == "activity.medium-sleep",
               let goodSleep = StarterTrackingCatalogue.itemsByKey["activity.good-sleep"].flatMap({ library.definition(for: $0) }) {
                // Keep all three ordinary sleep-quality choices near each other
                // in the abbreviated grid without rewriting the existing order.
                order = goodSleep.sortOrder + 1
            }
            definition = TrackingDefinition(id: item.id, content: item.content(order: order, group: group?.name ?? ""))
            context.insert(definition)
            library.include(definition)
        }
        library.bind(item.key, to: definition.id, in: context)
        return definition
    }
}
