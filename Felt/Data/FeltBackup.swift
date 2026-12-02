import Foundation
import SwiftData

/// A portable snapshot uses the same values as the live models. SwiftData
/// files and their write-ahead logs stay local to the device.
struct FeltBackup: Codable {
    var version = 1
    let createdAt: Date
    let entries: [Entry]
    let habits: [SavedHabit]
    let completions: [Completion]
    let library: Library

    struct Entry: Codable {
        let content: EntryContent
        let createdAt: Date
        let modifiedAt: Date
    }

    struct SavedHabit: Codable {
        let id: UUID
        let name: String
        let symbol: String
        let createdAt: Date
        let modifiedAt: Date
        let isArchived: Bool
        // Earlier backups and CloudKit records have no rule and stay manual.
        var logRule: HabitLogRule? = nil
        // An older client can read this goal as manual without mistaking an untick rule for a tick rule.
        var untickLogItemIDs: [UUID]? = nil
        // Existing backups decode with no continuations until an item is merged.
        var continuations: [HabitLogReplacement]? = nil
        // Set only in the CloudKit payload. Portable backups keep their original format.
        var cloudVersion: Int? = nil

        var resolvedLogRule: HabitLogRule? {
            untickLogItemIDs.map(HabitLogRule.untickWhenLogged) ?? logRule
        }
    }

    struct Completion: Codable {
        let id: UUID
        let habitID: UUID
        let dayKey: String
        let completedAt: Date
        let createdAt: Date
    }

    struct Library: Codable, Equatable {
        var definitions: [Definition]
        var groups: [Group]
        var bindings: [Binding]
        var memberships: [Placement]
        var exclusions: [Placement]
        var sensitiveGroups: [Privacy]
        var templates: [Template]
        var emotions: SelectionConfiguration
        var activities: SelectionConfiguration

        struct Definition: Codable, Equatable {
            let id: UUID
            let content: DefinitionContent
        }

        struct Group: Codable, Equatable {
            let id: UUID
            let kind: TrackingKind
            let content: TrackingGroupContent
        }

        struct Binding: Codable, Equatable {
            let key: String
            let target: UUID
        }

        struct Placement: Codable, Equatable {
            let definition: UUID
            let group: UUID
        }

        struct Privacy: Codable, Equatable {
            let group: UUID
            let isSensitive: Bool
            let concealsLogging: Bool
        }

        struct Template: Codable, Equatable {
            let name: String
            let text: String
        }
    }
}

enum FeltBackupError: LocalizedError {
    case unrecognized, unsupportedVersion, invalidRecords, passwordRequired, wrongPassword, keyDerivation

    var errorDescription: String? {
        switch self {
        case .unrecognized: "Felt couldn’t read this backup file."
        case .unsupportedVersion: "This backup uses a different format version. Update Felt and try again."
        case .invalidRecords: "The backup contains invalid or duplicate records."
        case .passwordRequired: "Enter the password for this backup."
        case .wrongPassword: "The password is incorrect or the backup was damaged."
        case .keyDerivation: "Felt couldn’t prepare the encryption key."
        }
    }
}

extension FeltStore {
    struct BackupRestoreResult {
        struct UnavailableGoal {
            let name: String
            let knownPublicItemNames: [String]
        }

        var entries = 0
        var habits = 0
        var completions = 0
        var restoredLibrary = false
        var restoredLogItems = 0
        var goalsWithUnavailableLogItems: [UnavailableGoal] = []
    }

    static func makeBackup(in context: ModelContext, includesEntries: Bool = true) throws -> FeltBackup {
        var entries: [FeltBackup.Entry] = []
        if includesEntries {
            let policy = try SensitiveJournalPolicy.load(in: context)
            entries = try context.fetch(FetchDescriptor<JournalEntry>(sortBy: [SortDescriptor(\.occurredAt)])).map {
                try backupEntry($0, privacy: policy)
            }
        }
        let links = Dictionary(grouping: try context.fetch(FetchDescriptor<HabitLogLink>()), by: \.habitID)
        let untickIDs = Set(try context.fetch(FetchDescriptor<HabitLogUntick>()).map(\.habitID))
        let continuations = Dictionary(grouping: try context.fetch(FetchDescriptor<HabitLogContinuation>()), by: \.habitID)
        let habits = try context.fetch(FetchDescriptor<Habit>()).map {
            let logRule = links[$0.id]?.first?.rule
            let untickItems = untickIDs.contains($0.id) ? logRule?.itemIDs : nil
            let replacements = HabitLogReplacement.normalized(continuations[$0.id, default: []].map(\.replacement),
                                                               selectedIDs: Set(logRule?.itemIDs ?? []))
            return FeltBackup.SavedHabit(id: $0.id, name: $0.name, symbol: $0.symbol, createdAt: $0.createdAt,
                                         modifiedAt: $0.modifiedAt, isArchived: $0.isArchived,
                                         logRule: untickItems == nil ? logRule : nil, untickLogItemIDs: untickItems,
                                         continuations: replacements.isEmpty ? nil : replacements)
        }
        let completions = try context.fetch(FetchDescriptor<HabitCompletion>()).map {
            FeltBackup.Completion(id: $0.id, habitID: $0.habitID, dayKey: $0.dayKey,
                                  completedAt: $0.completedAt, createdAt: $0.createdAt)
        }
        return try FeltBackup(createdAt: .now, entries: entries, habits: habits, completions: completions,
                              library: backupLibrary(in: context))
    }

    static func backupEntry(_ entry: JournalEntry, privacy: SensitiveJournalPolicy) throws -> FeltBackup.Entry {
        var snapshot = entry.fullSnapshot
        guard snapshot.isReadable else { throw FeltStoreError.unreadableHistory }
        // Carry the privacy decision even if a later restore uses a different library.
        if privacy.containsSensitiveContent(snapshot.content) { snapshot.content.isPrivate = true }
        return .init(content: snapshot.content, createdAt: entry.createdAt, modifiedAt: entry.modifiedAt)
    }

    /// The starter library can be replaced if it is still pristine. An
    /// established journal merges missing records and keeps its own library.
    static func restoreBackup(_ backup: FeltBackup, in context: ModelContext) throws -> BackupRestoreResult {
        try validateBackup(backup)
        let entries = try context.fetch(FetchDescriptor<JournalEntry>())
        let habits = try context.fetch(FetchDescriptor<Habit>())
        let completions = try context.fetch(FetchDescriptor<HabitCompletion>())
        let priorIntents = Dictionary(grouping: try context.fetch(FetchDescriptor<FeltCloudRestoreIntent>()), by: \.recordName)
        var habitIDs = Set(habits.map(\.id))
        let newHabits = backup.habits.filter { habitIDs.insert($0.id).inserted }
        let linkedHabits = newHabits.filter { $0.resolvedLogRule?.itemIDs != nil }
        var restoreLibrary = false
        if entries.isEmpty && habits.isEmpty && completions.isEmpty {
            let starter = try makeContainer(inMemory: true)
            try seedDefinitions(in: starter.mainContext)
            restoreLibrary = try backupLibrary(in: context) == backupLibrary(in: starter.mainContext)
        }

        return try commit(in: context) {
            var result = BackupRestoreResult(restoredLibrary: restoreLibrary)
            if restoreLibrary { try replaceStarterLibrary(with: backup.library, in: context) }

            // Mark only rows this restore actually inserts, replacing any
            // previous attempt for a row that the user deleted and restored again.
            func markRestored(_ name: String) {
                for intent in priorIntents[name, default: []] { context.delete(intent) }
                context.insert(FeltCloudRestoreIntent(recordName: name))
            }

            if !linkedHabits.isEmpty {
                let sourceItems = availableGoalItems(in: backup.library)
                if !restoreLibrary {
                    let recovered = try restoreGoalDefinitions(for: linkedHabits, available: sourceItems,
                                                               bindings: backup.library.bindings, in: context)
                    for id in recovered { markRestored(FeltCloudRecord.key("definition", id)) }
                    result.restoredLogItems = recovered.count
                }
                let usable = try availableGoalItemIDs(in: context)
                let sourceNames = Dictionary(uniqueKeysWithValues: sourceItems.map { ($0.id, $0.name) })
                result.goalsWithUnavailableLogItems = linkedHabits.compactMap { habit in
                    let selected = Set(habit.resolvedLogRule?.itemIDs ?? [])
                    let continued = HabitLogReplacement.normalized(habit.continuations ?? [], selectedIDs: selected)
                    let missing = selected.filter { id in
                        !usable.contains(id) && !continued.contains { $0.selectedID == id && usable.contains($0.replacementID) }
                    }
                    guard !missing.isEmpty else { return nil }
                    // Only name items that were publicly loggable in the source library.
                    let affected = missing.union(continued.filter { missing.contains($0.selectedID) }.map(\.replacementID))
                    let names = Set(affected.compactMap { sourceNames[$0] }).sorted()
                    return .init(name: habit.name, knownPublicItemNames: names)
                }
            }

            let entryIDs = Set(entries.map(\.id))
            for entry in backup.entries where !entryIDs.contains(entry.content.entryID) {
                context.insert(try JournalEntry(restoring: entry.content, createdAt: entry.createdAt, modifiedAt: entry.modifiedAt))
                markRestored(FeltCloudRecord.key("entry", entry.content.entryID))
                result.entries += 1
            }
            for habit in newHabits {
                context.insert(Habit(name: habit.name, symbol: habit.symbol, createdAt: habit.createdAt,
                                     id: habit.id, modifiedAt: habit.modifiedAt, isArchived: habit.isArchived))
                if let rule = habit.resolvedLogRule {
                    try applyHabitLogRule(rule, to: habit.id, continuations: habit.continuations ?? [], in: context)
                }
                markRestored(FeltCloudRecord.key("habit", habit.id))
                result.habits += 1
            }

            // One completion per civil day also avoids duplicates when two
            // installations tracked the same habit before a merge.
            let completionIDs = Set(completions.map(\.id))
            var days = Dictionary(grouping: completions, by: \.habitID).mapValues { Set($0.map(\.dayKey)) }
            for row in backup.completions where habitIDs.contains(row.habitID) && !completionIDs.contains(row.id) {
                if days[row.habitID, default: []].insert(row.dayKey).inserted {
                    context.insert(HabitCompletion(id: row.id, habitID: row.habitID, dayKey: row.dayKey,
                                                   completedAt: row.completedAt, createdAt: row.createdAt))
                    markRestored(FeltCloudRecord.key("completion", row.habitID, row.dayKey))
                    result.completions += 1
                }
            }
            try SensitiveJournalPolicy.load(in: context).sealExistingEntries(in: context)
            return result
        }
    }

    private static func restoreGoalDefinitions(for habits: [FeltBackup.SavedHabit], available: [TrackingDefinition],
                                               bindings: [FeltBackup.Library.Binding], in context: ModelContext) throws -> [UUID] {
        let linkedIDs = Set(habits.flatMap { habit -> [UUID] in
            let selected = habit.resolvedLogRule?.itemIDs ?? []
            let continued = HabitLogReplacement.normalized(habit.continuations ?? [], selectedIDs: Set(selected))
            return selected + continued.map(\.replacementID)
        })
        var existing = try context.fetch(FetchDescriptor<TrackingDefinition>())
        let missing = linkedIDs.subtracting(existing.map(\.id))
        guard !missing.isEmpty else { return [] }

        let destinationPrivacy = try SensitiveJournalPolicy.load(in: context)
        let localBindings = Dictionary(grouping: try context.fetch(FetchDescriptor<TrackingCatalogueBinding>()), by: \.key)
        let boundElsewhere = Set(bindings.compactMap { binding in
            localBindings[binding.key, default: []].contains { $0.targetID != binding.target } ? binding.target : nil
        })
        var restored: [UUID] = []
        for definition in available where missing.contains(definition.id) && !boundElsewhere.contains(definition.id) {
            // A matching name is not identity. Let the user choose a replacement when
            // there is a collision, including with an archived destination definition.
            let name = StarterTrackingCatalogue.normalize(definition.name)
            let peers = existing.filter { $0.kind == definition.kind }
            guard !name.isEmpty, !peers.contains(where: { StarterTrackingCatalogue.normalize($0.name) == name }),
                  !destinationPrivacy.hides(definition, unlocked: false) else { continue }
            var content = definition.content
            content.group = ""
            let lastOrder = peers.map(\.sortOrder).max() ?? -1
            content.sortOrder = lastOrder < .max ? lastOrder + 1 : lastOrder
            let restoredDefinition = TrackingDefinition(id: definition.id, content: content)
            context.insert(restoredDefinition)
            existing.append(restoredDefinition)
            restored.append(definition.id)
        }
        return restored
    }

    private static func availableGoalItems(in library: FeltBackup.Library) -> [TrackingDefinition] {
        // Use the source library’s privacy and placement rules before adding or
        // naming a backed-up item in a destination that keeps its own settings.
        let groups = library.groups.map { TrackingGroup(id: $0.id, kind: $0.kind, content: $0.content) }
        let definitions = library.definitions.map { TrackingDefinition(id: $0.id, content: $0.content) }
        let bindings = library.bindings.map { TrackingCatalogueBinding(key: $0.key, targetID: $0.target) }
        let memberships = library.memberships.map { ActivityGroupMembership(definitionID: $0.definition, groupID: $0.group) }
        let exclusions = library.exclusions.map { ActivityGroupExclusion(definitionID: $0.definition, groupID: $0.group) }
        let preferences = library.sensitiveGroups.map {
            SensitiveGroupPreference(groupID: $0.group, isSensitive: $0.isSensitive, concealsLogging: $0.concealsLogging)
        }
        let privacy = SensitiveJournalPolicy(groups: groups, definitions: definitions, bindings: bindings,
                                            memberships: memberships, preferences: preferences)
        return TrackingSelection.goalItems(definitions: definitions, groups: groups, memberships: memberships,
                                           exclusions: exclusions, privacy: privacy)
    }

    private static func availableGoalItemIDs(in context: ModelContext) throws -> Set<UUID> {
        let items = try TrackingSelection.goalItems(definitions: context.fetch(FetchDescriptor<TrackingDefinition>()),
                                                   groups: context.fetch(FetchDescriptor<TrackingGroup>()),
                                                   memberships: context.fetch(FetchDescriptor<ActivityGroupMembership>()),
                                                   exclusions: context.fetch(FetchDescriptor<ActivityGroupExclusion>()),
                                                   privacy: SensitiveJournalPolicy.load(in: context))
        return Set(items.map(\.id))
    }

    static func validateBackup(_ backup: FeltBackup) throws {
        guard backup.version == 1 else { throw FeltBackupError.unsupportedVersion }
        func unique<Key: Hashable>(_ keys: [Key]) -> Bool { Set(keys).count == keys.count }
        let library = backup.library
        guard unique(backup.entries.map(\.content.entryID)), unique(backup.habits.map(\.id)),
              unique(backup.completions.map(\.id)), unique(library.definitions.map(\.id)),
              unique(library.groups.map(\.id)), unique(library.bindings.map(\.key)),
              unique(library.sensitiveGroups.map(\.group)),
              library.definitions.allSatisfy({ $0.content.kind != .measurement || $0.content.measurement.isValid }) else {
            throw FeltBackupError.invalidRecords
        }
        for entry in backup.entries { try validate(entry.content) }
    }

    private static func backupLibrary(in context: ModelContext) throws -> FeltBackup.Library {
        let preferences = try context.fetch(FetchDescriptor<TrackingPreferences>()).first
        let definitions = try context.fetch(FetchDescriptor<TrackingDefinition>())
            .sorted { $0.id.uuidString < $1.id.uuidString }
            .map { FeltBackup.Library.Definition(id: $0.id, content: $0.content) }
        let groups = try context.fetch(FetchDescriptor<TrackingGroup>())
            .sorted { $0.id.uuidString < $1.id.uuidString }
            .map { FeltBackup.Library.Group(id: $0.id, kind: $0.kind, content: $0.content) }
        let bindings = try context.fetch(FetchDescriptor<TrackingCatalogueBinding>(sortBy: [SortDescriptor(\.key)]))
            .map { FeltBackup.Library.Binding(key: $0.key, target: $0.targetID) }
        let memberships = try context.fetch(FetchDescriptor<ActivityGroupMembership>())
            .map { FeltBackup.Library.Placement(definition: $0.definitionID, group: $0.groupID) }
        let exclusions = try context.fetch(FetchDescriptor<ActivityGroupExclusion>())
            .map { FeltBackup.Library.Placement(definition: $0.definitionID, group: $0.groupID) }
        let sensitive = try context.fetch(FetchDescriptor<SensitiveGroupPreference>())
            .sorted { $0.groupID.uuidString < $1.groupID.uuidString }
            .map { FeltBackup.Library.Privacy(group: $0.groupID, isSensitive: $0.isSensitive, concealsLogging: $0.concealsLogging) }
        let templates = try context.fetch(FetchDescriptor<JournalWritingTemplate>(sortBy: [SortDescriptor(\.name), SortDescriptor(\.text)]))
            .map { FeltBackup.Library.Template(name: $0.name, text: $0.text) }
        // Canonical order makes the pristine check independent of fetch order.
        let byPlacement: (FeltBackup.Library.Placement, FeltBackup.Library.Placement) -> Bool = {
            ($0.group.uuidString, $0.definition.uuidString) < ($1.group.uuidString, $1.definition.uuidString)
        }
        return .init(definitions: definitions, groups: groups, bindings: bindings,
                     memberships: memberships.sorted(by: byPlacement), exclusions: exclusions.sorted(by: byPlacement),
                     sensitiveGroups: sensitive, templates: templates,
                     emotions: preferences?.configuration(for: .emotion) ?? .defaults(for: .emotion),
                     activities: preferences?.configuration(for: .activity) ?? .defaults(for: .activity))
    }

    private static func replaceStarterLibrary(with library: FeltBackup.Library, in context: ModelContext) throws {
        // This runs only after comparing against the complete current starter
        // library. The surrounding transaction rolls back every change on error.
        func remove<Model: PersistentModel>(_: Model.Type) throws {
            for row in try context.fetch(FetchDescriptor<Model>()) { context.delete(row) }
        }
        try remove(TrackingDefinition.self)
        try remove(TrackingGroup.self)
        try remove(TrackingCatalogueBinding.self)
        try remove(ActivityGroupMembership.self)
        try remove(ActivityGroupExclusion.self)
        try remove(SensitiveGroupPreference.self)
        try remove(JournalWritingTemplate.self)
        for row in library.definitions { context.insert(TrackingDefinition(id: row.id, content: row.content)) }
        for row in library.groups { context.insert(TrackingGroup(id: row.id, kind: row.kind, content: row.content)) }
        for row in library.bindings { context.insert(TrackingCatalogueBinding(key: row.key, targetID: row.target)) }
        for row in library.memberships { context.insert(ActivityGroupMembership(definitionID: row.definition, groupID: row.group)) }
        for row in library.exclusions { context.insert(ActivityGroupExclusion(definitionID: row.definition, groupID: row.group)) }
        for row in library.sensitiveGroups {
            context.insert(SensitiveGroupPreference(groupID: row.group, isSensitive: row.isSensitive, concealsLogging: row.concealsLogging))
        }
        for row in library.templates { context.insert(JournalWritingTemplate(name: row.name, text: row.text)) }
        if let preferences = try context.fetch(FetchDescriptor<TrackingPreferences>()).first {
            preferences.apply(library.emotions, for: .emotion)
            preferences.apply(library.activities, for: .activity)
        }
    }
}
