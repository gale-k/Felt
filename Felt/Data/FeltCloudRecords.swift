import CryptoKit
import Foundation
import SwiftData

/// CloudKit identities follow Felt's logical IDs. Starter records created
/// independently on two devices therefore occupy the same server record.
enum FeltCloudRecord: Codable {
    case entry(FeltBackup.Entry)
    case habit(FeltBackup.SavedHabit)
    case completion(FeltBackup.Completion)
    case definition(FeltBackup.Library.Definition)
    case group(FeltBackup.Library.Group)
    case binding(FeltBackup.Library.Binding)
    case membership(FeltBackup.Library.Placement)
    case exclusion(FeltBackup.Library.Placement)
    case privacy(FeltBackup.Library.Privacy)
    case template(FeltBackup.Library.Template)
    case preferences(emotions: SelectionConfiguration, activities: SelectionConfiguration)

    var name: String {
        switch self {
        case .entry(let row): Self.key("entry", row.content.entryID)
        case .habit(let row): Self.key("habit", row.id)
        case .completion(let row): Self.key("completion", row.habitID, row.dayKey)
        case .definition(let row): Self.key("definition", row.id)
        case .group(let row): Self.key("group", row.id)
        case .binding(let row): Self.key("binding", row.key)
        case .membership(let row): Self.key("membership", row.group, row.definition)
        case .exclusion(let row): Self.key("exclusion", row.group, row.definition)
        case .privacy(let row): Self.key("privacy", row.group)
        case .template(let row): Self.key("template", row.name, row.text)
        case .preferences: Self.key("preferences")
        }
    }

    var editedAt: Date? {
        switch self {
        case .entry(let row): row.modifiedAt
        case .habit(let row): row.modifiedAt
        default: nil
        }
    }

    static func key(_ kind: String, _ fields: any CustomStringConvertible...) -> String {
        // Length-prefix values to distinguish, for example, two template
        // names and texts that contain the same separator.
        let identity = fields.map { field in
            let value = field.description
            return "\(value.utf8.count):\(value)"
        }.joined()
        let suffix = digest(Data(identity.utf8))
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "=", with: "")
        return kind + "-" + suffix
    }

    static func digest(_ bytes: Data) -> String {
        Data(SHA256.hash(data: bytes)).base64EncodedString()
    }

    struct Snapshot {
        let record: FeltCloudRecord
        let bytes: Data
        let digest: String

        init(_ record: FeltCloudRecord) throws {
            self.record = record
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            bytes = try encoder.encode(record)
            digest = FeltCloudRecord.digest(bytes)
        }
    }

    static func snapshots(_ backup: FeltBackup) throws -> [String: Snapshot] {
        let library = backup.library
        var records: [FeltCloudRecord] = []
        records += backup.entries.map(Self.entry)
        records += backup.habits.map(Self.habit)
        records += backup.completions.map(Self.completion)
        records += library.definitions.map(Self.definition)
        records += library.groups.map(Self.group)
        records += library.bindings.map(Self.binding)
        records += library.memberships.map(Self.membership)
        records += library.exclusions.map(Self.exclusion)
        records += library.sensitiveGroups.map(Self.privacy)
        records += library.templates.map(Self.template)
        records.append(.preferences(emotions: library.emotions, activities: library.activities))
        var result: [String: Snapshot] = [:]
        for record in records {
            let snapshot = try Snapshot(record)
            if let previous = result[record.name] {
                // Older local data can already have equivalent habit days.
                // Prefer the latest edit when duplicate logical IDs exist.
                let candidate = (record.editedAt ?? .distantPast, snapshot.digest)
                let current = (previous.record.editedAt ?? .distantPast, previous.digest)
                if candidate <= current { continue }
            }
            result[record.name] = snapshot
        }
        return result
    }
}

/// A common version distinguishes a remote edit from one made on this device.
/// Existing edits are preserved against untouched starters during first sync.
struct FeltCloudChange {
    static let deleted = "deleted"

    enum Direction: Equatable { case settled, upload, download }

    static func direction(local: String?, localDate: Date?, remote: String?, remoteDate: Date?,
                          common: String?, starter: String?) -> Direction {
        let local = local ?? deleted
        if local == remote || (local == deleted && remote == nil) { return .settled }
        guard let remote else { return .upload }
        guard let common else {
            if remote == starter && local != deleted { return .upload }
            if local != deleted, remote != deleted, let localDate, let remoteDate, localDate > remoteDate { return .upload }
            return .download
        }
        if remote == common { return .upload }
        if local == common { return .download }
        if local != deleted, remote != deleted, let localDate, let remoteDate, localDate > remoteDate { return .upload }
        // A simultaneous delete and edit keeps the edited copy.
        return remote == deleted && local != deleted ? .upload : .download
    }
}

extension FeltStore {
    struct CloudChange {
        let name: String
        let before: String?
        let record: FeltCloudRecord?
    }

    /// Apply a batch together. The caller plans from a committed snapshot;
    /// comparing it here protects a local edit made during the download.
    static func applyCloudChanges(_ changes: [CloudChange], in context: ModelContext) throws {
        guard !changes.isEmpty else { return }
        let current = try FeltCloudRecord.snapshots(makeBackup(in: context))
        let local = try cloudModels(in: context)
        try commit(in: context) {
            for change in changes where current[change.name]?.digest == change.before {
                let matches = local[change.name, default: []]
                if let row = change.record {
                    try applyCloudRecord(row, to: matches.first, in: context)
                    for duplicate in matches.dropFirst() { context.delete(duplicate) }
                } else {
                    for model in matches { context.delete(model) }
                }
            }
            try SensitiveJournalPolicy.load(in: context).sealExistingEntries(in: context)
        }
    }

    private static func cloudModels(in context: ModelContext) throws -> [String: [any PersistentModel]] {
        var index: [String: [any PersistentModel]] = [:]
        func collect<Model: PersistentModel>(_: Model.Type, named: (Model) -> String) throws {
            for row in try context.fetch(FetchDescriptor<Model>()) { index[named(row), default: []].append(row) }
        }
        try collect(JournalEntry.self) { FeltCloudRecord.key("entry", $0.id) }
        try collect(Habit.self) { FeltCloudRecord.key("habit", $0.id) }
        try collect(HabitCompletion.self) { FeltCloudRecord.key("completion", $0.habitID, $0.dayKey) }
        try collect(TrackingDefinition.self) { FeltCloudRecord.key("definition", $0.id) }
        try collect(TrackingGroup.self) { FeltCloudRecord.key("group", $0.id) }
        try collect(TrackingCatalogueBinding.self) { FeltCloudRecord.key("binding", $0.key) }
        try collect(ActivityGroupMembership.self) { FeltCloudRecord.key("membership", $0.groupID, $0.definitionID) }
        try collect(ActivityGroupExclusion.self) { FeltCloudRecord.key("exclusion", $0.groupID, $0.definitionID) }
        try collect(SensitiveGroupPreference.self) { FeltCloudRecord.key("privacy", $0.groupID) }
        try collect(JournalWritingTemplate.self) { FeltCloudRecord.key("template", $0.name, $0.text) }
        try collect(TrackingPreferences.self) { _ in FeltCloudRecord.key("preferences") }
        return index
    }

    private static func applyCloudRecord(_ row: FeltCloudRecord, to existing: (any PersistentModel)?, in context: ModelContext) throws {
        switch row {
        case .entry(let item):
            try validate(item.content)
            if let entry = existing as? JournalEntry {
                guard entry.historyIsReadable else { throw FeltStoreError.unreadableHistory }
                var content = item.content
                if entry.content.isPrivate == true { content.isPrivate = true }
                try entry.applyRestored(content, createdAt: item.createdAt, modifiedAt: item.modifiedAt)
            } else {
                context.insert(try JournalEntry(restoring: item.content, createdAt: item.createdAt, modifiedAt: item.modifiedAt))
            }
        case .habit(let item):
            if let habit = existing as? Habit {
                habit.applySynced(name: item.name, symbol: item.symbol, archived: item.isArchived, modifiedAt: item.modifiedAt)
            } else {
                context.insert(Habit(name: item.name, symbol: item.symbol, createdAt: item.createdAt, id: item.id,
                                     modifiedAt: item.modifiedAt, isArchived: item.isArchived))
            }
        case .completion(let item):
            if let existing { context.delete(existing) }
            context.insert(HabitCompletion(id: item.id, habitID: item.habitID, dayKey: item.dayKey,
                                           completedAt: item.completedAt, createdAt: item.createdAt))
        case .definition(let item):
            guard item.content.kind != .measurement || item.content.measurement.isValid else { throw FeltBackupError.invalidRecords }
            if let definition = existing as? TrackingDefinition {
                guard definition.kind == item.content.kind else { throw FeltStoreError.changedDefinitionKind }
                definition.apply(item.content)
            } else {
                context.insert(TrackingDefinition(id: item.id, content: item.content))
            }
        case .group(let item):
            if let group = existing as? TrackingGroup {
                guard group.kind == item.kind else { throw FeltStoreError.changedDefinitionKind }
                group.apply(item.content)
            } else {
                context.insert(TrackingGroup(id: item.id, kind: item.kind, content: item.content))
            }
        case .binding(let item):
            if let binding = existing as? TrackingCatalogueBinding { binding.redirect(to: item.target) }
            else { context.insert(TrackingCatalogueBinding(key: item.key, targetID: item.target)) }
        case .membership(let item):
            if existing == nil { context.insert(ActivityGroupMembership(definitionID: item.definition, groupID: item.group)) }
        case .exclusion(let item):
            if existing == nil { context.insert(ActivityGroupExclusion(definitionID: item.definition, groupID: item.group)) }
        case .privacy(let item):
            if let preference = existing as? SensitiveGroupPreference {
                preference.apply(isSensitive: item.isSensitive, concealsLogging: item.concealsLogging)
            } else {
                context.insert(SensitiveGroupPreference(groupID: item.group, isSensitive: item.isSensitive, concealsLogging: item.concealsLogging))
            }
        case .template(let item):
            if existing == nil { context.insert(JournalWritingTemplate(name: item.name, text: item.text)) }
        case .preferences(let emotions, let activities):
            let preferences = existing as? TrackingPreferences ?? TrackingPreferences()
            preferences.apply(emotions, for: .emotion)
            preferences.apply(activities, for: .activity)
            preferences.markSeedRevision(StarterDefinitions.revision)
            if existing == nil { context.insert(preferences) }
        }
    }
}
