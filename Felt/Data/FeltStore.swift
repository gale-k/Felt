import Foundation
import SwiftData

enum FeltSchemaV1: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [JournalEntry.self, TrackingDefinition.self, Habit.self, HabitCompletion.self]
    }
}

enum FeltSchemaV2: VersionedSchema {
    static var versionIdentifier = Schema.Version(2, 0, 0)

    static var models: [any PersistentModel.Type] {
        FeltSchemaV1.models + [TrackingGroup.self, TrackingPreferences.self]
    }
}

enum FeltSchemaV3: VersionedSchema {
    static var versionIdentifier = Schema.Version(3, 0, 0)

    static var models: [any PersistentModel.Type] {
        FeltSchemaV2.models + [TrackingCatalogueBinding.self, ActivityGroupMembership.self, JournalWritingTemplate.self]
    }
}

enum FeltSchemaV4: VersionedSchema {
    static var versionIdentifier = Schema.Version(4, 0, 0)

    static var models: [any PersistentModel.Type] {
        FeltSchemaV3.models + [SensitiveGroupPreference.self]
    }
}

/// Existing libraries begin with every previous logging placement intact.
enum FeltSchemaV5: VersionedSchema {
    static var versionIdentifier = Schema.Version(5, 0, 0)
    static var models: [any PersistentModel.Type] { FeltSchemaV4.models + [ActivityGroupExclusion.self] }
}

enum FeltSchemaV6: VersionedSchema {
    static var versionIdentifier = Schema.Version(6, 0, 0)
    static var models: [any PersistentModel.Type] { FeltSchemaV5.models + [HabitLogLink.self] }
}

enum FeltSchemaV7: VersionedSchema {
    static var versionIdentifier = Schema.Version(7, 0, 0)
    static var models: [any PersistentModel.Type] { FeltSchemaV6.models + [HabitLogUntick.self] }
}

/// A backup restore records its pending sync intent in the same transaction.
enum FeltSchemaV8: VersionedSchema {
    static var versionIdentifier = Schema.Version(8, 0, 0)
    static var models: [any PersistentModel.Type] { FeltSchemaV7.models + [FeltCloudRestoreIntent.self] }
}

/// Goal item merges add dated matches without rewriting existing log rules.
enum FeltSchemaV9: VersionedSchema {
    static var versionIdentifier = Schema.Version(9, 0, 0)
    static var models: [any PersistentModel.Type] { FeltSchemaV8.models + [HabitLogContinuation.self] }
}

enum FeltMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [FeltSchemaV1.self, FeltSchemaV2.self, FeltSchemaV3.self, FeltSchemaV4.self, FeltSchemaV5.self,
         FeltSchemaV6.self, FeltSchemaV7.self, FeltSchemaV8.self, FeltSchemaV9.self]
    }
    static var stages: [MigrationStage] {
        [.lightweight(fromVersion: FeltSchemaV1.self, toVersion: FeltSchemaV2.self),
         .lightweight(fromVersion: FeltSchemaV2.self, toVersion: FeltSchemaV3.self),
         .lightweight(fromVersion: FeltSchemaV3.self, toVersion: FeltSchemaV4.self),
         .lightweight(fromVersion: FeltSchemaV4.self, toVersion: FeltSchemaV5.self),
         .lightweight(fromVersion: FeltSchemaV5.self, toVersion: FeltSchemaV6.self),
         .lightweight(fromVersion: FeltSchemaV6.self, toVersion: FeltSchemaV7.self),
         .lightweight(fromVersion: FeltSchemaV7.self, toVersion: FeltSchemaV8.self),
         .lightweight(fromVersion: FeltSchemaV8.self, toVersion: FeltSchemaV9.self)]
    }
}

enum FeltStoreError: LocalizedError, Equatable {
    case emptyEntry
    case duplicateObservation
    case invalidMeasurement
    case invalidEmotionIntensity
    case unreadableHistory
    case entryChanged
    case entryDeleted
    case emptyName
    case changedDefinitionKind
    case duplicateGroup
    case unscheduledDay
    case emptyHabitLogRule
    case unsupportedDraft
    case draftOccupied
    case draftChanged

    var errorDescription: String? {
        switch self {
        case .emptyEntry: "Add a mood, a note or something you tracked before saving."
        case .duplicateObservation: "An observation can appear only once in an entry."
        case .invalidMeasurement: "Check the measurement range, step or value."
        case .invalidEmotionIntensity: "Choose an emotion intensity from 1 to 5."
        case .unreadableHistory: "Some recorded details could not be read. The entry was kept as it was."
        case .entryChanged: "This entry changed after you opened it. Your edits are still open."
        case .entryDeleted: "This entry was deleted after you opened it. Your edits are still open."
        case .emptyName: "Enter a name before saving."
        case .changedDefinitionKind: "Choose the original tracking type before saving."
        case .duplicateGroup: "A group with this name already exists."
        case .unscheduledDay: "This habit was not scheduled for that day."
        case .emptyHabitLogRule: "Choose at least one log item."
        case .unsupportedDraft: "This draft was created by a different version of Felt."
        case .draftOccupied: "Another Felt window has this draft. You can still save a separate entry here."
        case .draftChanged: "The draft changed while this window was open. Reopen Log to see the current draft."
        }
    }
}

/// SwiftUI uses the main context. Every write commits explicitly or restores
/// the context, which keeps a failed operation from appearing in the timeline.
@MainActor
enum FeltStore {
    #if DEBUG
    static var isolatedTestDraft: EntryContent?
    #endif

    static func makeContainer(inMemory: Bool = false, storeURL: URL? = nil) throws -> ModelContainer {
        let schema = Schema(versionedSchema: FeltSchemaV9.self)
        let configuration: ModelConfiguration
        if let storeURL {
            configuration = ModelConfiguration("Felt", schema: schema, url: storeURL, cloudKitDatabase: .none)
        } else {
            configuration = ModelConfiguration(
                "Felt", schema: schema, isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none
            )
        }
        let container = try ModelContainer(
            for: schema, migrationPlan: FeltMigrationPlan.self, configurations: [configuration]
        )
        container.mainContext.autosaveEnabled = false
        return container
    }

    /// The seed revision is committed with the changes. Relaunching can't undo edits,
    /// revive an archived group, or insert a starter skipped because of a name clash.
    static func seedDefinitions(in context: ModelContext) throws {
        let preferences = try context.fetch(FetchDescriptor<TrackingPreferences>()).first
        guard (preferences?.starterRevision ?? 0) < StarterDefinitions.revision else { return }
        let definitions = try context.fetch(FetchDescriptor<TrackingDefinition>())
        let groups = try context.fetch(FetchDescriptor<TrackingGroup>())
        try commit(in: context) {
            let preferences = preferences ?? {
                let inserted = TrackingPreferences()
                context.insert(inserted)
                return inserted
            }()
            if preferences.starterRevision < 2 {
                refreshStarterDefinitions(definitions, fresh: definitions.isEmpty, in: context)
                try seedGroups(groups, in: context)
            }
            if preferences.starterRevision < 3 {
                try updateGroupedLoggingStarters(in: context)
            } else if preferences.starterRevision < 4 {
                try refreshGroupedStarterIcons(in: context)
            }
            if preferences.starterRevision < 5 { try seedTrackingCatalogue(in: context) }
            if preferences.starterRevision < 6 {
                try seedPrivateMeasurements(in: context)
                try SensitiveJournalPolicy.load(in: context).sealExistingEntries(in: context)
            }
            if preferences.starterRevision < 7 {
                try SensitiveJournalPolicy.preserveHistory(in: context) { try consolidateStarterGroups(in: context) }
            }
            preferences.markSeedRevision(StarterDefinitions.revision)
        }
    }

    static func saveSelectionConfiguration(
        _ configuration: SelectionConfiguration, for kind: TrackingKind,
        preferences: TrackingPreferences, in context: ModelContext
    ) throws {
        try commit(in: context) { preferences.apply(configuration, for: kind) }
    }

    static func saveGroup(
        _ content: TrackingGroupContent, kind: TrackingKind, editing existing: TrackingGroup? = nil,
        privacy: TrackingGroupPrivacy? = nil, in context: ModelContext
    ) throws {
        var content = content
        content.name = content.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.name.isEmpty else { throw FeltStoreError.emptyName }
        let groups = try context.fetch(FetchDescriptor<TrackingGroup>())
        if content.name != existing?.name, groups.contains(where: {
            $0.kind == kind && $0.id != existing?.id && $0.name.localizedStandardCompare(content.name) == .orderedSame
        }) {
            throw FeltStoreError.duplicateGroup
        }

        var members: [TrackingDefinition] = []
        if let existing, existing.name != content.name {
            let oldName = existing.name
            members = try context.fetch(FetchDescriptor<TrackingDefinition>(predicate: #Predicate { $0.group == oldName }))
                .filter { $0.kind == kind }
        }
        try commit(in: context) {
            if let existing {
                let renameMembersAndUpdate = {
                    for member in members {
                        var revised = member.content
                        revised.group = content.name
                        member.apply(revised)
                    }
                    existing.apply(content)
                }
                if kind == .activity && (existing.name != content.name || privacy != nil) {
                    // Classify from both sides of the save so a simultaneous rename
                    // or privacy change cannot leave earlier observations exposed.
                    try SensitiveJournalPolicy.preserveHistory(in: context, reseal: privacy != nil) {
                        if let privacy {
                            try writeGroupPrivacy(privacy, for: existing.id, in: context)
                            if privacy.sensitive && existing.name != content.name {
                                // A historical observation may only have the old group name
                                // if its definition was moved or removed in the meantime.
                                try SensitiveJournalPolicy.load(in: context).sealExistingEntries(in: context)
                            }
                        }
                        renameMembersAndUpdate()
                    }
                } else {
                    renameMembersAndUpdate()
                }
            } else {
                context.insert(TrackingGroup(kind: kind, content: content))
            }
        }
    }

    static func reorderGroups(_ groups: [TrackingGroup], in context: ModelContext) throws {
        try commit(in: context) {
            for (index, group) in groups.enumerated() where group.sortOrder != index {
                var revised = group.content
                revised.sortOrder = index
                group.apply(revised)
            }
        }
    }

    private static func refreshStarterDefinitions(_ definitions: [TrackingDefinition], fresh: Bool, in context: ModelContext) {
        let byID = Dictionary(grouping: definitions, by: \.id)
        var currentNames = Dictionary(grouping: definitions, by: { $0.kind }).mapValues { definitions in
            Dictionary(grouping: definitions, by: { nameKey($0.name) }).mapValues(\.count)
        }

        for starter in StarterDefinitions.all {
            let target = starter.content
            let targetKey = nameKey(target.name)
            let taken = currentNames[target.kind, default: [:]][targetKey, default: 0] > 0
            if let existing = byID[starter.id]?.first {
                guard let legacy = starter.legacy else { continue }
                var revised = existing.content
                var changed = false

                // An old generic icon can be recognised by its original value.
                // Custom empty icons, symbols and emoji are all kept.
                if existing.icon == legacy.icon, existing.icon != target.icon {
                    revised.icon = target.icon
                    changed = true
                }
                if existing.name == legacy.name, existing.name != target.name, !taken {
                    currentNames[target.kind, default: [:]][nameKey(existing.name), default: 0] -= 1
                    currentNames[target.kind, default: [:]][targetKey, default: 0] += 1
                    revised.name = target.name
                    changed = true
                }
                // Ungrouped was the only default in v1. Only move a still-default
                // definition so a customised item's empty group remains meaningful.
                if existing.group == legacy.group, existing.group != target.group,
                   existing.name == legacy.name, existing.icon == legacy.icon, existing.colorHex == legacy.colorHex {
                    revised.group = target.group
                    changed = true
                }
                if changed { existing.apply(revised) }
            } else {
                // Keep the user's copy of a newly introduced emotion. Existing
                // activity names intentionally include University in two groups.
                if taken && (target.kind == .emotion || (fresh && target.kind == .activity)) { continue }
                context.insert(TrackingDefinition(id: starter.id, content: target))
                currentNames[target.kind, default: [:]][targetKey, default: 0] += 1
            }
        }
    }

    private static func seedGroups(_ existing: [TrackingGroup], in context: ModelContext) throws {
        let definitions = try context.fetch(FetchDescriptor<TrackingDefinition>())
        for kind in [TrackingKind.emotion, .activity] {
            var names = Set(existing.filter { $0.kind == kind }.map(\.name))
            let defaults = StarterDefinitions.groups.filter { $0.kind == kind }
            for group in defaults where names.insert(group.content.name).inserted {
                context.insert(TrackingGroup(id: group.id, kind: kind, content: group.content))
            }

            // V1 represents user-created groups by name on their member definitions.
            let custom = Set(definitions.filter { $0.kind == kind && !$0.group.isEmpty }.map(\.group))
            let nextOrder = max(defaults.count - 1, existing.filter { $0.kind == kind }.map(\.sortOrder).max() ?? -1) + 1
            for (index, name) in custom.subtracting(names).sorted().enumerated() {
                context.insert(TrackingGroup(kind: kind, content: .init(name: name, sortOrder: nextOrder + index)))
            }
        }
    }

    private static func updateGroupedLoggingStarters(in context: ModelContext) throws {
        let definitions = try context.fetch(FetchDescriptor<TrackingDefinition>())
        var groups = try context.fetch(FetchDescriptor<TrackingGroup>()).filter { $0.kind == .activity }
        let oldGroups = StarterDefinitions.groups.filter { $0.kind == .activity }
        let original = Dictionary(uniqueKeysWithValues: oldGroups.map { ($0.id, $0.content.sortOrder) })
        let keptDefaultOrder = groups.allSatisfy { group in
            original[group.id].map { $0 == group.sortOrder } ?? true
        }
        var next = (groups.map(\.sortOrder).max() ?? -1) + 1
        for (index, starter) in GroupedLoggingStarters.newGroups.enumerated() where !groups.contains(where: { $0.name == starter.name }) {
            let group = TrackingGroup(id: StarterDefinitions.identifier(9, index), kind: .activity,
                                      content: .init(name: starter.name, icon: starter.icon,
                                                     colorHex: starter.colour, sortOrder: next))
            context.insert(group)
            groups.append(group)
            next += 1
        }
        if keptDefaultOrder {
            let leading = GroupedLoggingStarters.sectionOrder.compactMap { name in groups.first { $0.name == name } }
            let ids = Set(leading.map(\.id))
            let remainder = groups.filter { !ids.contains($0.id) }.sorted { $0.sortOrder < $1.sortOrder }
            for (index, group) in (leading + remainder).enumerated() {
                var content = group.content
                content.sortOrder = index
                group.apply(content)
            }
        }

        let existing = Dictionary(grouping: definitions, by: \.id)
        let archived = Set(groups.filter(\.isArchived).map(\.name))
        for starter in StarterDefinitions.all where starter.content.kind == .activity {
            let prior = starter.content
            guard let item = existing[starter.id]?.first, let destination = GroupedLoggingStarters.destination(for: prior),
                  groups.contains(where: { $0.name == destination }),
                  !archived.contains(prior.group), !archived.contains(destination),
                  item.name == prior.name, item.icon == prior.icon, item.colorHex == prior.colorHex,
                  item.group == prior.group, item.sortOrder == prior.sortOrder else { continue }
            // Only untouched stock assignments move. Group names and all
            // journal snapshots retain their IDs and historical meaning.
            var content = item.content
            content.group = destination
            item.apply(content)
        }
        var names = Dictionary(grouping: definitions, by: \.kind)
            .mapValues { Set($0.map { nameKey($0.name) }) }
        for starter in GroupedLoggingStarters.items {
            let item = starter.content
            let aliases = GroupedLoggingStarters.names(matching: item.name).map(nameKey)
            guard existing[starter.id] == nil,
                  aliases.allSatisfy({ !names[item.kind, default: []].contains($0) }),
                  item.kind != .activity || !archived.contains(item.group) else { continue }
            context.insert(TrackingDefinition(id: starter.id, content: item))
            names[item.kind, default: []].insert(nameKey(item.name))
        }
    }

    private static func refreshGroupedStarterIcons(in context: ModelContext) throws {
        let definitions = try context.fetch(FetchDescriptor<TrackingDefinition>())
        let byID = Dictionary(grouping: definitions, by: \.id)
        for (slot, previousIcon) in GroupedLoggingStarters.previousIcons {
            let id = StarterDefinitions.identifier(7, slot)
            guard let definition = byID[id]?.first,
                  let target = GroupedLoggingStarters.items.first(where: { $0.id == id })?.content,
                  definition.icon == previousIcon, definition.name == target.name,
                  definition.group == target.group, definition.colorHex == target.colorHex else { continue }
            var revised = definition.content
            revised.icon = target.icon
            definition.apply(revised)
        }
    }

    private static func nameKey(_ name: String) -> String {
        name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    @discardableResult
    static func saveEntry(
        _ content: EntryContent, replacing original: EntryContent? = nil, in context: ModelContext,
        privacy: SensitiveJournalPolicy? = nil
    ) throws -> JournalEntry {
        try validate(content)

        let id = content.entryID
        let match = try context.fetch(
            FetchDescriptor<JournalEntry>(predicate: #Predicate { $0.id == id })
        ).first
        let snapshot = match?.fullSnapshot
        if snapshot?.isReadable == false { throw FeltStoreError.unreadableHistory }
        let current = snapshot?.content
        var revised = content
        // A private entry stays protected even if its tracking group changes.
        if current?.isPrivate == true || privacy?.containsSensitiveContent(content) == true {
            revised.isPrivate = true
        }
        if let original {
            // A cloud update can preserve the timestamp. Compare the snapshot
            // opened by the editor and require the original row to still exist.
            guard let current else { throw FeltStoreError.entryDeleted }
            guard current == original else { throw FeltStoreError.entryChanged }
        } else if let match {
            // A retry after an interrupted save may recognise the same data and
            // clear its draft, but it must never replace a saved journal entry.
            guard current == revised else { throw FeltStoreError.entryChanged }
            return match
        }

        return try commit(in: context, changedEntryNames: [FeltCloudRecord.key("entry", id)]) {
            let entry = match ?? JournalEntry(id: id)
            try entry.apply(revised)
            if match == nil { context.insert(entry) }
            return entry
        }
    }

    static func delete(_ entry: JournalEntry, in context: ModelContext) throws {
        try commit(in: context, changedEntryNames: [FeltCloudRecord.key("entry", entry.id)]) { context.delete(entry) }
    }

    @discardableResult
    static func saveConflictingDraftAsSeparateEntry(
        _ draft: EntryContent, in context: ModelContext, privacy: SensitiveJournalPolicy
    ) throws -> JournalEntry {
        let id = draft.entryID
        let previous = try context.fetch(FetchDescriptor<JournalEntry>(predicate: #Predicate { $0.id == id })).first?.preview
        var copy = draft
        copy.entryID = UUID()
        // A newer saved version may have been made private after the draft was written.
        if let previous, !previous.isReadable || privacy.containsSensitiveContent(previous.content) {
            copy.isPrivate = true
        }
        return try saveEntry(copy, in: context, privacy: privacy)
    }

    @discardableResult
    static func saveDefinition(
        _ content: DefinitionContent, editing existing: TrackingDefinition? = nil, in context: ModelContext
    ) throws -> TrackingDefinition {
        var content = content
        content.name = content.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.name.isEmpty else { throw FeltStoreError.emptyName }
        if let existing, existing.kind != content.kind { throw FeltStoreError.changedDefinitionKind }

        if content.kind == .measurement {
            guard content.measurement.isValid else { throw FeltStoreError.invalidMeasurement }
            content.measurement.unit = content.measurement.unit.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        return try commit(in: context) {
            if let existing {
                let changesClassification = (existing.kind == .activity && existing.group != content.group)
                    || (existing.kind == .measurement && existing.name != content.name)
                if changesClassification {
                    try SensitiveJournalPolicy.preserveHistory(in: context) { existing.apply(content) }
                } else {
                    existing.apply(content)
                }
                return existing
            }
            let inserted = TrackingDefinition(content: content)
            context.insert(inserted)
            return inserted
        }
    }

    /// Keep a canonical option for future logging while retaining archived IDs
    /// and the snapshots that historical charts still depend on.
    static func mergeForFutureLogging(_ source: TrackingDefinition, into target: TrackingDefinition,
                                      at date: Date = .now, in context: ModelContext) throws {
        guard source.id != target.id, source.kind == target.kind, !target.isArchived else {
            throw FeltStoreError.changedDefinitionKind
        }
        try commit(in: context) {
            try SensitiveJournalPolicy.preserveHistory(in: context) {
                try retireDuplicateForLogging(source, into: target, at: date, in: context)
            }
        }
    }

    /// Share the merge operation with seed upgrades while committing just once.
    /// Current aliases and secondary placements follow the retained definition.
    static func retireDuplicateForLogging(_ source: TrackingDefinition, into target: TrackingDefinition,
                                         at date: Date = .now, in context: ModelContext) throws {
        let sourceID = source.id
        let targetID = target.id
        let bindings = try context.fetch(FetchDescriptor<TrackingCatalogueBinding>(
            predicate: #Predicate { $0.targetID == sourceID }
        ))
        for binding in bindings { binding.redirect(to: targetID) }
        let oldLinks = try context.fetch(FetchDescriptor<ActivityGroupMembership>(
            predicate: #Predicate { $0.definitionID == sourceID }
        ))
        let currentLinks = try context.fetch(FetchDescriptor<ActivityGroupMembership>(
            predicate: #Predicate { $0.definitionID == targetID }
        ))
        var occupied = Set(currentLinks.map(\.groupID))
        for link in oldLinks {
            if occupied.insert(link.groupID).inserted { link.redirect(to: targetID) }
            else { context.delete(link) }
        }
        try continueHabitLogs(from: sourceID, to: targetID, at: date, in: context)
        var retired = source.content
        retired.isArchived = true
        if source.isFavorite && !target.isFavorite {
            var canonical = target.content
            canonical.isFavorite = true
            target.apply(canonical)
        }
        source.apply(retired)
    }

    static func reorderDefinitions(_ definitions: [TrackingDefinition], in context: ModelContext) throws {
        try commit(in: context) {
            for (index, definition) in definitions.enumerated() where definition.sortOrder != index {
                var content = definition.content
                content.sortOrder = index
                definition.apply(content)
            }
        }
    }

    static func insert(_ habit: Habit, logRule: HabitLogRule? = nil, in context: ModelContext) throws {
        guard !habit.name.isEmpty else { throw FeltStoreError.emptyName }
        try commit(in: context) {
            context.insert(habit)
            if let logRule { try applyHabitLogRule(logRule, to: habit.id, in: context) }
        }
    }

    static func update(_ habit: Habit, name: String, logRule: HabitLogRule?, continuations: [HabitLogReplacement] = [],
                       in context: ModelContext) throws {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw FeltStoreError.emptyName }
        try commit(in: context) {
            // An explicit replacement follows only future observations. Its original selection stays in the rule.
            try applyHabitLogRule(logRule, to: habit.id, continuations: continuations, in: context)
            habit.update(name: name)
        }
    }

    /// Used inside the same transaction for local edits, restore and sync.
    static func applyHabitLogRule(_ rule: HabitLogRule?, to habitID: UUID, continuations: [HabitLogReplacement] = [],
                                  in context: ModelContext) throws {
        if rule?.itemIDs?.isEmpty == true { throw FeltStoreError.emptyHabitLogRule }
        let links = try context.fetch(FetchDescriptor<HabitLogLink>(predicate: #Predicate { $0.habitID == habitID }))
        if let rule {
            if let first = links.first { first.apply(rule) }
            else { context.insert(HabitLogLink(habitID: habitID, rule: rule)) }
        }
        for obsolete in links.dropFirst(rule == nil ? 0 : 1) { context.delete(obsolete) }

        // Save the direction and its observation IDs together, including when switching rule types.
        let markers = try context.fetch(FetchDescriptor<HabitLogUntick>(predicate: #Predicate { $0.habitID == habitID }))
        if case .untickWhenLogged = rule {
            if markers.isEmpty { context.insert(HabitLogUntick(habitID: habitID)) }
            for duplicate in markers.dropFirst() { context.delete(duplicate) }
        } else {
            for marker in markers { context.delete(marker) }
        }
        try updateHabitContinuations(habitID, selectedIDs: Set(rule?.itemIDs ?? []), adding: continuations, in: context)
    }

    private static func updateHabitContinuations(_ habitID: UUID, selectedIDs: Set<UUID>, adding incoming: [HabitLogReplacement],
                                                 in context: ModelContext) throws {
        let stored = try context.fetch(FetchDescriptor<HabitLogContinuation>(predicate: #Predicate { $0.habitID == habitID }))
        let desired = HabitLogReplacement.normalized(stored.map(\.replacement) + incoming, selectedIDs: selectedIDs)
        var missing = Set(desired)
        for continuation in stored where missing.remove(continuation.replacement) == nil { context.delete(continuation) }
        for replacement in desired where missing.contains(replacement) {
            context.insert(HabitLogContinuation(habitID: habitID, replacement: replacement))
        }
    }

    private static func continueHabitLogs(from source: UUID, to target: UUID, at date: Date, in context: ModelContext) throws {
        let links = try context.fetch(FetchDescriptor<HabitLogLink>())
        guard !links.isEmpty else { return }
        let existing = Dictionary(grouping: try context.fetch(FetchDescriptor<HabitLogContinuation>()), by: \.habitID)
        let habits = Dictionary(grouping: try context.fetch(FetchDescriptor<Habit>()), by: \.id)
        for link in links {
            let selected = Set(link.rule.itemIDs ?? [])
            // A chain of merges keeps matching the intermediate item for its
            // recorded history and starts matching the latest one from this merge.
            let replacements = existing[link.habitID, default: []].map(\.replacement)
            var additions = replacements.filter { $0.replacementID == source }.map {
                HabitLogReplacement(selectedID: $0.selectedID, replacementID: target, startsAt: max(date, $0.startsAt))
            }
            if selected.contains(source) { additions.append(.init(selectedID: source, replacementID: target, startsAt: date)) }
            let desired = HabitLogReplacement.normalized(replacements + additions, selectedIDs: selected)
            guard Set(desired) != Set(replacements) else { continue }
            try updateHabitContinuations(link.habitID, selectedIDs: selected, adding: additions, in: context)
            habits[link.habitID]?.first?.markLogRuleChanged(at: date)
        }
    }

    static func setArchived(_ archived: Bool, for habit: Habit, in context: ModelContext) throws {
        try commit(in: context) { habit.setArchived(archived) }
    }

    static func toggleCompletion(
        for habit: Habit, on date: Date, in context: ModelContext, calendar: Calendar = .current
    ) throws {
        guard habit.isScheduled(on: date, calendar: calendar) else { throw FeltStoreError.unscheduledDay }

        let habitID = habit.id
        let dayKey = HabitCompletion.dayKey(for: date, calendar: calendar)
        let matches = try context.fetch(FetchDescriptor<HabitCompletion>(predicate: #Predicate {
            $0.habitID == habitID && $0.dayKey == dayKey
        }))
        try commit(in: context) {
            if matches.isEmpty {
                context.insert(HabitCompletion(habitID: habitID, day: date, calendar: calendar))
            } else {
                // Undo the day once even if a future importer supplies duplicates.
                for completion in matches { context.delete(completion) }
            }
        }
    }

    /// Check entry invariants for both ordinary edits and backup restoration.
    static func validate(_ content: EntryContent) throws {
        guard content.hasContent else { throw FeltStoreError.emptyEntry }
        let attachmentBytes = content.attachments?.reduce(0) { $0 + $1.data.count } ?? 0
        guard attachmentBytes <= JournalAttachment.byteLimit else { throw JournalAttachment.Failure.tooLarge }

        guard Set(content.emotions.map(\.id)).count == content.emotions.count,
              Set(content.activities.map(\.id)).count == content.activities.count,
              Set(content.measurements.map(\.id)).count == content.measurements.count else {
            throw FeltStoreError.duplicateObservation
        }
        guard content.emotions.allSatisfy({ emotion in
            emotion.intensity.map { (1...5).contains($0) } ?? true
        }) else { throw FeltStoreError.invalidEmotionIntensity }
        guard content.measurements.allSatisfy({
            $0.configuration.isValid && $0.configuration.contains($0.value)
        }) else { throw FeltStoreError.invalidMeasurement }
    }

    static func commit<T>(in context: ModelContext, notifiesObservers: Bool = true,
                          changedEntryNames: Set<String>? = nil, _ changes: () throws -> T) throws -> T {
        do {
            let result = try changes()
            if context.hasChanges {
                try context.save()
                // Local-only sync metadata does not require another reconciliation pass.
                if notifiesObservers {
                    // A missing record set means wider changes may affect effective privacy.
                    let info = changedEntryNames.map { ["feltChangedEntries": $0] }
                    NotificationCenter.default.post(name: .feltStoreCommitted, object: context, userInfo: info)
                }
            }
            return result
        } catch {
            context.rollback()
            throw error
        }
    }
}

extension Notification.Name {
    static let feltStoreCommitted = Notification.Name("FeltStoreCommitted")
}

extension Notification {
    var feltChangedEntryNames: Set<String>? { userInfo?["feltChangedEntries"] as? Set<String> }
}
