import Foundation
import SwiftData

enum FeltSchemaV1: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [JournalEntry.self, TrackingDefinition.self, Habit.self, HabitCompletion.self]
    }
}

enum FeltMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [FeltSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

enum FeltStoreError: LocalizedError, Equatable {
    case emptyEntry
    case duplicateObservation
    case invalidMeasurement
    case invalidEmotionIntensity
    case unreadableHistory
    case emptyName
    case changedDefinitionKind
    case unscheduledDay
    case unsupportedDraft
    case draftOccupied

    var errorDescription: String? {
        switch self {
        case .emptyEntry: "Add a mood, a note or something you tracked before saving."
        case .duplicateObservation: "An observation can appear only once in an entry."
        case .invalidMeasurement: "Check the measurement range, step or value."
        case .invalidEmotionIntensity: "Choose an emotion intensity from 1 to 5."
        case .unreadableHistory: "Some recorded details could not be read. The entry was kept as it was."
        case .emptyName: "Enter a name before saving."
        case .changedDefinitionKind: "Choose the original tracking type before saving."
        case .unscheduledDay: "This habit was not scheduled for that day."
        case .unsupportedDraft: "This draft was created by a different version of Felt."
        case .draftOccupied: "Another unfinished entry is already saved on this device."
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
        let schema = Schema(versionedSchema: FeltSchemaV1.self)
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

    static func seedDefinitions(in context: ModelContext) throws {
        let knownIDs = Set(try context.fetch(FetchDescriptor<TrackingDefinition>()).map(\.id))

        // Stable IDs let seed replay fill gaps without replacing a person's
        // edits or archive decisions. A synced library will also need deduplication.
        try commit(in: context) {
            for starter in StarterDefinitions.all where !knownIDs.contains(starter.id) {
                context.insert(TrackingDefinition(id: starter.id, content: starter.content))
            }
        }
    }

    @discardableResult
    static func saveEntry(
        _ content: EntryContent, editing existing: JournalEntry? = nil, in context: ModelContext
    ) throws -> JournalEntry {
        try validate(content)

        // The ID survives draft preservation. If the app stopped after saving
        // the entry but before clearing its draft, retrying updates that row.
        let id = content.entryID
        let match = try existing ?? context.fetch(
            FetchDescriptor<JournalEntry>(predicate: #Predicate { $0.id == id })
        ).first
        if let match, !match.historyIsReadable { throw FeltStoreError.unreadableHistory }

        return try commit(in: context) {
            let entry = match ?? JournalEntry(id: id)
            try entry.apply(content)
            if match == nil { context.insert(entry) }
            return entry
        }
    }

    static func delete(_ entry: JournalEntry, in context: ModelContext) throws {
        try commit(in: context) { context.delete(entry) }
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
                existing.apply(content)
                return existing
            }
            let inserted = TrackingDefinition(content: content)
            context.insert(inserted)
            return inserted
        }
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

    static func insert(_ habit: Habit, in context: ModelContext) throws {
        guard !habit.name.isEmpty else { throw FeltStoreError.emptyName }
        try commit(in: context) { context.insert(habit) }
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

    private static func validate(_ content: EntryContent) throws {
        guard content.hasContent else { throw FeltStoreError.emptyEntry }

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

    private static func commit<T>(in context: ModelContext, _ changes: () throws -> T) throws -> T {
        do {
            let result = try changes()
            if context.hasChanges { try context.save() }
            return result
        } catch {
            context.rollback()
            throw error
        }
    }
}
