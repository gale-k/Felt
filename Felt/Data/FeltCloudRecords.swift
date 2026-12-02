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

    static let protectedHabitVersion = 2

    var wireVersion: Int {
        if case .habit(let habit) = self { return habit.cloudVersion ?? 1 }
        return 1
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

    static func isEntryName(_ name: String) -> Bool { name.hasPrefix("entry-") }

    static func affectsPrivacy(_ name: String) -> Bool {
        ["definition-", "group-", "binding-", "membership-", "privacy-"].contains { name.hasPrefix($0) }
    }

    struct Snapshot {
        let record: FeltCloudRecord
        let bytes: Data
        let digest: String
        let legacyDigest: String?

        init(_ record: FeltCloudRecord) throws {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            // Legacy clients could re-encode a habit without its rule. A
            // digest-covered marker makes even an intentional clear versioned.
            if case .habit(var habit) = record {
                habit.cloudVersion = nil
                legacyDigest = FeltCloudRecord.digest(try encoder.encode(FeltCloudRecord.habit(habit)))
                habit.cloudVersion = FeltCloudRecord.protectedHabitVersion
                self.record = .habit(habit)
            } else {
                self.record = record
                legacyDigest = nil
            }
            bytes = try encoder.encode(self.record)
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
            if let previous = result[record.name], !snapshot.isNewer(than: previous) { continue }
            result[record.name] = snapshot
        }
        return result
    }
}

extension FeltCloudRecord.Snapshot {
    // Older local data may have more than one row for the same logical ID.
    func isNewer(than other: Self) -> Bool {
        (record.editedAt ?? .distantPast, digest) > (other.record.editedAt ?? .distantPast, other.digest)
    }

    // Sealing an existing entry can change its wire digest between batches.
    // Compare the entire previous payload, including attachments and edit dates,
    // so this exception cannot accept a concurrent journal edit.
    func matchesBeforePrivacySeal(_ digest: String) throws -> Bool {
        guard case .entry(let entry) = record, entry.content.isPrivate == true else { return false }
        var content = entry.content
        content.isPrivate = nil
        if try Self(.entry(.init(content: content, createdAt: entry.createdAt, modifiedAt: entry.modifiedAt))).digest == digest {
            return true
        }
        // Older records or imported backups can include an explicit false.
        content.isPrivate = false
        return try Self(.entry(.init(content: content, createdAt: entry.createdAt, modifiedAt: entry.modifiedAt))).digest == digest
    }
}

/// A common version distinguishes a remote edit from one made on this device.
/// Existing edits are preserved against untouched starters during first sync.
struct FeltCloudChange {
    static let deleted = "deleted"

    enum Direction: Equatable { case settled, upload, download }

    static func direction(local: String?, localDate: Date?, remote: String?, remoteDate: Date?,
                          common: String?, starter: String?, legacyLocalDigest: String? = nil) -> Direction {
        let local = local ?? deleted
        if local == remote || (local == deleted && remote == nil) { return .settled }
        guard let remote else { return .upload }
        // Treat the old and new encodings as the same ancestor when the
        // local goal only changed format and the server sent a real edit.
        let base: String? = if let common, remote != common, legacyLocalDigest == common { local } else { common }
        guard let common = base else {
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
        let entryID: UUID?

        init(name: String, before: String?, record: FeltCloudRecord?, entryID: UUID? = nil) {
            self.name = name
            self.before = before
            self.record = record
            // Live records carry their ID. A tombstone uses the known local ID
            // since the logical CloudKit name contains only its hash.
            if case .entry(let entry) = record { self.entryID = entry.content.entryID }
            else { self.entryID = entryID }
        }
    }

    // Fetch identities without dereferencing journal history. Only selected
    // groups will open and encode their attachment-bearing snapshots.
    static func cloudEntryGroups(in context: ModelContext, ids: [UUID]? = nil) throws -> [String: [JournalEntry]] {
        let descriptor: FetchDescriptor<JournalEntry>
        if let ids {
            guard !ids.isEmpty else { return [:] }
            descriptor = FetchDescriptor(predicate: #Predicate { ids.contains($0.id) })
        } else {
            descriptor = FetchDescriptor()
        }
        return Dictionary(grouping: try context.fetch(descriptor)) { FeltCloudRecord.key("entry", $0.id) }
    }

    static func cloudEntrySnapshot(_ entries: [JournalEntry], privacy: SensitiveJournalPolicy) throws -> FeltCloudRecord.Snapshot? {
        var newest: FeltCloudRecord.Snapshot?
        for entry in entries {
            let snapshot = try FeltCloudRecord.Snapshot(.entry(backupEntry(entry, privacy: privacy)))
            if let previous = newest, !snapshot.isNewer(than: previous) { continue }
            newest = snapshot
        }
        return newest
    }

    /// Apply a batch together. The caller plans from a committed snapshot;
    /// report later local changes so sync can replay the skipped downloads.
    @discardableResult
    static func applyCloudChanges(_ changes: [CloudChange], in context: ModelContext) throws -> Set<String> {
        guard !changes.isEmpty else { return [] }
        let entryNames = Set(changes.map(\.name).filter(FeltCloudRecord.isEntryName))
        let entriesOnly = changes.allSatisfy { FeltCloudRecord.isEntryName($0.name) }
        let current = entriesOnly ? [:] : try FeltCloudRecord.snapshots(makeBackup(in: context, includesEntries: false))
        let privacy = try SensitiveJournalPolicy.load(in: context)
        let changesPrivacy = changes.contains { FeltCloudRecord.affectsPrivacy($0.name) }
        let entryIDs = changes.compactMap(\.entryID)
        guard entryIDs.count == entryNames.count else { throw FeltCloudIssue.invalidRecord }
        let entries = try cloudEntryGroups(in: context, ids: entryIDs)
        let local = entriesOnly ? [:] : try cloudLibraryModels(in: context)
        return try commit(in: context, changedEntryNames: entriesOnly ? entryNames : nil) {
            // Older clients may have hidden existing history without sealing it.
            // Keep that history protected before a download can remove its classification.
            if changesPrivacy { try privacy.sealExistingEntries(in: context) }
            var skipped: Set<String> = []
            for change in changes {
                let matches: [any PersistentModel]
                let isCurrent: Bool
                if entryNames.contains(change.name) {
                    let entryMatches = entries[change.name, default: []]
                    matches = entryMatches
                    let snapshot = try cloudEntrySnapshot(entryMatches, privacy: privacy)
                    if snapshot?.digest == change.before {
                        isCurrent = true
                    } else if let snapshot, let before = change.before {
                        isCurrent = try snapshot.matchesBeforePrivacySeal(before)
                    } else {
                        isCurrent = false
                    }
                } else {
                    matches = local[change.name, default: []]
                    isCurrent = current[change.name]?.digest == change.before
                }
                guard isCurrent else {
                    skipped.insert(change.name)
                    continue
                }
                if let row = change.record {
                    try applyCloudRecord(row, to: matches.first, privacy: changesPrivacy ? nil : privacy, in: context)
                    for duplicate in matches.dropFirst() { context.delete(duplicate) }
                } else {
                    for model in matches {
                        if let habit = model as? Habit { try applyHabitLogRule(nil, to: habit.id, in: context) }
                        context.delete(model)
                    }
                }
            }
            // Only classification changes can make unrelated entries newly private.
            if changesPrivacy { try SensitiveJournalPolicy.load(in: context).sealExistingEntries(in: context) }
            return skipped
        }
    }

    private static func cloudLibraryModels(in context: ModelContext) throws -> [String: [any PersistentModel]] {
        var index: [String: [any PersistentModel]] = [:]
        func collect<Model: PersistentModel>(_: Model.Type, named: (Model) -> String) throws {
            for row in try context.fetch(FetchDescriptor<Model>()) { index[named(row), default: []].append(row) }
        }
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

    private static func applyCloudRecord(_ row: FeltCloudRecord, to existing: (any PersistentModel)?,
                                         privacy: SensitiveJournalPolicy?, in context: ModelContext) throws {
        switch row {
        case .entry(let item):
            try validate(item.content)
            var content = item.content
            if privacy?.containsSensitiveContent(content) == true { content.isPrivate = true }
            if let entry = existing as? JournalEntry {
                let snapshot = entry.fullSnapshot
                guard snapshot.isReadable else { throw FeltStoreError.unreadableHistory }
                if snapshot.content.isPrivate == true { content.isPrivate = true }
                try entry.applyRestored(content, createdAt: item.createdAt, modifiedAt: item.modifiedAt)
            } else {
                context.insert(try JournalEntry(restoring: content, createdAt: item.createdAt, modifiedAt: item.modifiedAt))
            }
        case .habit(let item):
            if let habit = existing as? Habit {
                habit.applySynced(name: item.name, symbol: item.symbol, archived: item.isArchived, modifiedAt: item.modifiedAt)
            } else {
                context.insert(Habit(name: item.name, symbol: item.symbol, createdAt: item.createdAt, id: item.id,
                                     modifiedAt: item.modifiedAt, isArchived: item.isArchived))
            }
            // An absent rule in a legacy payload is ambiguous. A protected
            // record can explicitly change a linked habit back to manual.
            if item.cloudVersion == FeltCloudRecord.protectedHabitVersion || item.resolvedLogRule != nil {
                try applyHabitLogRule(item.resolvedLogRule, to: item.id, continuations: item.continuations ?? [], in: context)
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
