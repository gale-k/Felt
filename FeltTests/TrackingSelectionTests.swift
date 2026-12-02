import Foundation
import SwiftData
import Testing
@testable import Felt

@MainActor
struct TrackingSelectionTests {
    @Test func manualLogOrderPreservesExistingPreferencesAndUnavailableItems() {
        let old = Data(#"{"expansion":"collapsed","itemOrder":"favourites","abbreviated":false,"hidden":true}"#.utf8)
        var options = LoggingGroupOptions(data: old)
        #expect(options.expansion == .collapsed && options.itemOrder == .favourites && !options.abbreviated && options.hidden)

        let first = UUID()
        let second = UUID()
        let third = UUID()
        let new = UUID()
        let moved = options.move(first, to: third, in: [first, second, third])
        #expect(moved)
        #expect(options.itemOrder == .manual)
        #expect(options.ordering([first, second, third, new]) == [second, third, first, new])
        let movedMissing = options.move(new, to: first, in: [first, second, third])
        #expect(!movedMissing)
        let movedAgain = options.move(first, to: second, in: [second, first])
        #expect(movedAgain)
        let reloaded = LoggingGroupOptions(data: options.encoded)
        #expect(reloaded.ordering([first, second, third, new]) == [first, third, second, new])
        #expect(reloaded.expansion == .collapsed && reloaded.hidden && !reloaded.abbreviated)
    }

    @Test func upgradesAnExistingV1StoreWithoutReplacingDefinitionsOrSnapshots() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "journal.store")
        let fixture = try writeLegacyFixture(to: url)

        let container = try FeltStore.makeContainer(storeURL: url)
        let context = container.mainContext
        try FeltStore.seedDefinitions(in: context)
        let definitions = try context.fetch(FetchDescriptor<TrackingDefinition>())
        let groups = try context.fetch(FetchDescriptor<TrackingGroup>())
        let entry = try #require(context.fetch(FetchDescriptor<JournalEntry>()).first)
        let happiness = try #require(definitions.first { $0.id == fixture.happinessID })
        let reading = try #require(definitions.first { $0.id == fixture.readingID })
        let custom = try #require(definitions.first { $0.id == fixture.customID })
        #expect(happiness.name == "Happy")
        #expect(happiness.icon == "sun.max.fill")
        #expect(happiness.group == "Joy and positivity")
        #expect(reading.icon == "book.fill")
        #expect(reading.group == "Hobbies")
        #expect(custom.name == "Still")
        #expect(custom.icon == "🌙")
        #expect(custom.colorHex == "#123456")
        #expect(custom.group == "Evening")
        #expect(custom.sortOrder == 71)
        #expect(custom.isFavorite && custom.isArchived)
        #expect(groups.contains { $0.kind == .emotion && $0.name == "Evening" })
        #expect(definitions.filter { $0.kind == .emotion && $0.name == "Focused" }.count == 1)
        #expect(definitions.filter { $0.kind == .emotion && $0.name == "Excited" }.count == 1)
        #expect(definitions.contains { $0.kind == .emotion && $0.name == "Excitement" })
        #expect(entry.content == fixture.entry)

        // Going back to the original text or icon is an intentional edit after migration.
        var revised = happiness.content
        revised.name = "Happiness"
        revised.icon = "heart"
        revised.group = ""
        try FeltStore.saveDefinition(revised, editing: happiness, in: context)
        try FeltStore.seedDefinitions(in: context)
        #expect(happiness.name == "Happiness")
        #expect(happiness.icon == "heart")
        #expect(happiness.group.isEmpty)
        #expect(try context.fetchCount(FetchDescriptor<TrackingDefinition>()) == definitions.count)
        #expect(entry.content == fixture.entry)
    }

    @Test func groupChangesReachCurrentSelectionAndLeaveHistoricalObservationsIntact() throws {
        let container = try FeltStore.makeContainer(inMemory: true)
        let context = container.mainContext
        try FeltStore.seedDefinitions(in: context)
        let groups = try context.fetch(FetchDescriptor<TrackingGroup>())
        let definitions = try context.fetch(FetchDescriptor<TrackingDefinition>())
        let group = try #require(groups.first { $0.kind == .activity && $0.name == "Hobbies" })
        let reading = try #require(definitions.first { $0.kind == .activity && $0.name == "Reading" })
        let initial = TrackingSelection(kind: .activity, definitions: definitions, groups: groups)
        var draft = EntryContent()
        initial.toggle(reading.id, in: &draft)
        #expect(draft.activities.first?.colorHex == group.colorHex)
        let entry = try FeltStore.saveEntry(draft, in: context)

        var changes = group.content
        changes.name = "Quiet time"
        changes.isArchived = true
        changes.colorHex = "#445566"
        try FeltStore.saveGroup(changes, kind: .activity, editing: group, in: context)
        #expect(reading.group == "Quiet time")
        #expect(entry.activities.first?.group == "Hobbies")
        #expect(entry.activities.first?.colorHex == draft.activities.first?.colorHex)

        let archived = TrackingSelection(kind: .activity, definitions: definitions, groups: groups)
        #expect(!archived.available.contains { $0.id == reading.id })
        #expect(archived.selected(draft).map(\.id) == [reading.id])
        archived.toggle(reading.id, in: &draft)
        #expect(draft.activities.isEmpty)

        changes.isArchived = false
        try FeltStore.saveGroup(changes, kind: .activity, editing: group, in: context)
        let restored = TrackingSelection(kind: .activity, definitions: definitions, groups: groups)
        restored.toggle(reading.id, in: &draft)
        #expect(draft.activities.first?.group == "Quiet time")
        #expect(draft.activities.first?.colorHex == "#445566")
    }

    @Test func appearancePreferencesAreIndependentAndSurviveAReopen() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "journal.store")
        try writeStyleFixture(to: url)

        let container = try FeltStore.makeContainer(storeURL: url)
        let context = container.mainContext
        try FeltStore.seedDefinitions(in: context)
        let preferences = try #require(context.fetch(FetchDescriptor<TrackingPreferences>()).first)
        #expect(preferences.configuration(for: .emotion).style == .pills)
        #expect(preferences.configuration(for: .emotion).source == .recent)
        #expect(preferences.configuration(for: .emotion).startsCollapsed)
        #expect(preferences.configuration(for: .activity).style == .tiles)
        #expect(preferences.configuration(for: .activity).source == .suggested)
        #expect(!preferences.configuration(for: .activity).startsCollapsed)
    }

    @Test func starterIconsAreDistinctAndAvailableOnTheRuntime() {
        for kind in TrackingKind.selectableKinds {
            let symbols = StarterDefinitions.all.filter { $0.content.kind == kind }.map { $0.content.icon }
            #expect(Set(symbols).count == symbols.count)
            let unavailable = symbols.filter { !TrackingIcon.hasSymbol($0) }
            #expect(unavailable.isEmpty, "Unavailable \(kind.rawValue) symbols: \(unavailable)")
        }
        let activitySymbols = (StarterDefinitions.all + GroupedLoggingStarters.items)
            .filter { $0.content.kind == .activity }.map { $0.content.icon }
        #expect(Set(activitySymbols).count == activitySymbols.count)
        let newSymbols = GroupedLoggingStarters.items.map { $0.content.icon } + GroupedLoggingStarters.newGroups.map(\.icon)
        #expect(newSymbols.filter { !TrackingIcon.hasSymbol($0) }.isEmpty)
        let unavailableGroups = StarterDefinitions.groups.map { $0.content.icon }.filter { !TrackingIcon.hasSymbol($0) }
        #expect(unavailableGroups.isEmpty, "Unavailable group symbols: \(unavailableGroups)")
    }

    @Test func groupedStarterUpdateKeepsCustomAssignmentsAndAvoidsDuplicateNames() throws {
        let container = try FeltStore.makeContainer(inMemory: true)
        let context = container.mainContext
        try FeltStore.seedDefinitions(in: context)
        let preferences = try #require(context.fetch(FetchDescriptor<TrackingPreferences>()).first)
        let definitions = try context.fetch(FetchDescriptor<TrackingDefinition>())
        let walking = try #require(definitions.first { $0.name == "Walking" })
        let gym = try #require(definitions.first { $0.name == "Gym" })
        #expect(walking.group == "Health")
        let sections = TrackingSelection(kind: .activity, definitions: definitions,
                                         groups: try context.fetch(FetchDescriptor<TrackingGroup>()))
        #expect(Array(sections.loggingSections(matching: "").prefix(8).map(\.title)) == GroupedLoggingStarters.sectionOrder)
        #expect(sections.loggingSections(matching: "Watching TV").flatMap(\.items).map(\.name) == ["Television"])
        #expect(definitions.filter { $0.kind == .activity && $0.name == "University" }.count == 1)

        var custom = gym.content
        custom.group = "My training"
        custom.icon = "🏋️"
        try FeltStore.saveDefinition(custom, editing: gym, in: context)
        preferences.markSeedRevision(2)
        try FeltStore.seedDefinitions(in: context)
        #expect(gym.group == "My training")
        #expect(gym.icon == "🏋️")
        #expect(try context.fetchCount(FetchDescriptor<TrackingDefinition>()) == definitions.count)
    }

    @Test func attachmentAndImportantDaySurviveSavingAndMergingKeepsHistory() throws {
        let container = try FeltStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let first = try FeltStore.saveDefinition(.init(kind: .activity, name: "Read", isFavorite: true), in: context)
        let target = try FeltStore.saveDefinition(.init(kind: .activity, name: "Reading"), in: context)
        let attachment = JournalAttachment(fileName: "Note.txt", type: "public.plain-text", data: Data("A note".utf8))
        let original = EntryContent(activities: [first.activityObservation(note: "A chapter")],
                                    attachments: [attachment], importantDay: "Anniversary")
        let entry = try FeltStore.saveEntry(original, in: context)
        let encoded = try JSONEncoder().encode(original)
        #expect(try JSONDecoder().decode(EntryContent.self, from: encoded) == original)
        try FeltStore.mergeForFutureLogging(first, into: target, in: context)
        #expect(first.isArchived && target.isFavorite)
        #expect(entry.content == original)
    }

    private func writeLegacyFixture(to url: URL) throws ->
        (entry: EntryContent, happinessID: UUID, readingID: UUID, customID: UUID) {
        let schema = Schema(versionedSchema: FeltSchemaV1.self)
        let configuration = ModelConfiguration("Felt", schema: schema, url: url, cloudKitDatabase: .none)
        // A v1 container writes the actual previous schema, including its definition IDs.
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let context = container.mainContext
        let wanted = ["Happiness", "Reading", "Calmness", "Excitement"]
        var legacy: [String: TrackingDefinition] = [:]
        for starter in StarterDefinitions.all {
            guard let original = starter.legacy, wanted.contains(original.name) else { continue }
            let definition = TrackingDefinition(id: starter.id, content: original)
            context.insert(definition)
            legacy[original.name] = definition
        }
        let happiness = try #require(legacy["Happiness"])
        let reading = try #require(legacy["Reading"])
        let custom = try #require(legacy["Calmness"])
        var edited = custom.content
        edited.name = "Still"
        edited.icon = "🌙"
        edited.colorHex = "#123456"
        edited.group = "Evening"
        edited.sortOrder = 71
        edited.isFavorite = true
        edited.isArchived = true
        custom.apply(edited)
        context.insert(TrackingDefinition(content: .init(kind: .emotion, name: "Focused")))
        context.insert(TrackingDefinition(content: .init(kind: .emotion, name: "Excited")))

        let original = EntryContent(
            emotions: [happiness.emotionObservation(intensity: 4), custom.emotionObservation()],
            activities: [reading.activityObservation(note: "Chapter three")]
        )
        try FeltStore.saveEntry(original, in: context)
        return (original, happiness.id, reading.id, custom.id)
    }

    private func writeStyleFixture(to url: URL) throws {
        let container = try FeltStore.makeContainer(storeURL: url)
        let context = container.mainContext
        try FeltStore.seedDefinitions(in: context)
        let preferences = try #require(context.fetch(FetchDescriptor<TrackingPreferences>()).first)
        #expect(preferences.configuration(for: .emotion).style == .tiles)
        #expect(preferences.configuration(for: .activity).style == .tiles)
        preferences.markSeedRevision(2)
        try FeltStore.saveSelectionConfiguration(
            .init(style: .pills, source: .recent, startsCollapsed: true),
            for: .emotion, preferences: preferences, in: context
        )
    }
}
