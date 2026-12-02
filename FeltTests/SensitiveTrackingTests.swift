import Foundation
import SwiftData
import Testing
@testable import Felt

@MainActor
struct SensitiveTrackingTests {
    @Test func romanceAndSexualWellbeingCatalogueHasAllRequestedOptions() throws {
        let catalogue = StarterTrackingCatalogue.bundled
        let expected = [
            "romance": ["Date", "Date night", "Kissing", "Cuddling", "Hugging", "Affection", "Quality time",
                        "Romantic gesture", "Meaningful conversation", "Felt loved", "Felt appreciated", "Missed partner",
                        "Time apart", "Argument", "Disagreement", "Reconciliation", "Relationship milestone"],
            "sexual-wellbeing": ["Sex", "Masturbation", "Orgasm", "High libido", "Medium libido", "Low libido", "No libido",
                                  "Sexual satisfaction", "Sexual dissatisfaction", "Sexual frustration", "Sexual discomfort",
                                  "Contraception", "Sexual health appointment"]
        ]
        for (key, required) in expected {
            let group = try #require(catalogue.groups.first { $0.key == key })
            let items = StarterTrackingCatalogue.items(in: group)
            #expect(!group.enabledByDefault && group.sensitiveByDefault == true)
            #expect(Set(items.flatMap(\.names)).isSuperset(of: required))
            #expect(items.allSatisfy { TrackingIcon.hasSymbol($0.icon) })
        }
        let measures = catalogue.items.filter { $0.privateMeasurement == true }
        #expect(Set(measures.map(\.name)) == ["Libido", "Sexual satisfaction", "Relationship satisfaction",
                                             "Physical intimacy", "Emotional intimacy", "Sexual discomfort"])
        #expect(measures.allSatisfy { $0.measurement?.isValid == true })
    }

    @Test func groupPrivacySealsExistingSharedActivitiesAndRestrictsEveryOutboundSurface() throws {
        let container = try FeltStore.makeContainer(inMemory: true)
        let context = container.mainContext
        try FeltStore.seedDefinitions(in: context)
        let date = try #require(context.fetch(FetchDescriptor<TrackingDefinition>()).first { $0.name == "Date" })
        let content = EntryContent(title: "Private title", note: "Private free text", activities: [date.activityObservation()])
        let entry = try FeltStore.saveEntry(content, in: context)
        let modified = entry.modifiedAt

        let romance = try #require(StarterTrackingCatalogue.bundled.groups.first { $0.key == "romance" })
        let presetDate = try #require(StarterTrackingCatalogue.itemsByKey["activity.date"])
        try FeltStore.enableCatalogueGroup(romance, itemIDs: [presetDate.id], in: context)
        let policy = try SensitiveJournalPolicy.load(in: context)
        let sealed = entry.content
        #expect(sealed.isPrivate == true && entry.modifiedAt == modified)
        #expect(sealed.activities == content.activities)
        #expect(policy.hides(date, unlocked: false))
        #expect(!policy.hides(date, unlocked: true))
        for surface: SensitiveJournalPolicy.Surface in [.journal, .calendar, .statistics] {
            #expect(!policy.allows(sealed, on: surface))
            #expect(policy.allows(sealed, on: surface, unlocked: true))
        }
        for surface: SensitiveJournalPolicy.Surface in [.widget, .notification, .memory, .sharedReport, .export] {
            #expect(!policy.allows(sealed, on: surface, unlocked: true))
        }
        let publicEntry = EntryContent(note: "A public note")
        let exportRows = [sealed, publicEntry].filter { policy.allows($0, on: .export, unlocked: true) }
        let exported = JournalCSVDocument(entries: exportRows).text
        #expect(exported.contains("A public note"))
        #expect(!exported.contains("Private title") && !exported.contains("Private free text"))

        let group = try #require(context.fetch(FetchDescriptor<TrackingGroup>()).first { $0.name == "Romance" })
        try FeltStore.saveGroup(group.content, kind: .activity, editing: group,
                                privacy: .init(sensitive: true, concealed: true), in: context)
        let concealed = try SensitiveJournalPolicy.load(in: context)
        #expect(concealed.hides(date, unlocked: true))
        #expect(!concealed.hides(date, unlocked: true, showConcealed: true))
        try FeltStore.saveGroup(group.content, kind: .activity, editing: group,
                                privacy: .init(sensitive: false, concealed: false), in: context)
        let unmarked = try SensitiveJournalPolicy.load(in: context)
        #expect(!unmarked.hides(date, unlocked: false))
        #expect(!unmarked.allows(entry.content, on: .export))
    }

    @Test func groupPrivacySealsHistoryOnlyWithAValidGroupSave() throws {
        let container = try FeltStore.makeContainer(inMemory: true)
        let context = container.mainContext
        try FeltStore.saveGroup(.init(name: "Audit group"), kind: .activity, in: context)
        try FeltStore.saveGroup(.init(name: "Occupied name"), kind: .activity, in: context)
        let group = try #require(context.fetch(FetchDescriptor<TrackingGroup>()).first { $0.name == "Audit group" })
        let item = try FeltStore.saveDefinition(.init(kind: .activity, name: "Audit item", group: group.name), in: context)
        let entry = try FeltStore.saveEntry(.init(activities: [item.activityObservation()]), in: context)
        let formerItem = try FeltStore.saveDefinition(.init(kind: .activity, name: "Moved item", group: group.name), in: context)
        let historicalEntry = try FeltStore.saveEntry(.init(activities: [formerItem.activityObservation()]), in: context)
        var moved = formerItem.content
        moved.group = "Occupied name"
        try FeltStore.saveDefinition(moved, editing: formerItem, in: context)

        var edited = group.content
        edited.name = "Occupied name"
        let privacy = TrackingGroupPrivacy(sensitive: true, concealed: true)
        #expect(throws: FeltStoreError.duplicateGroup) {
            try FeltStore.saveGroup(edited, kind: .activity, editing: group, privacy: privacy, in: context)
        }
        let publicPolicy = try SensitiveJournalPolicy.load(in: context)
        #expect(!publicPolicy.isSensitive(groupID: group.id) && entry.content.isPrivate != true)

        edited.name = "Renamed audit group"
        try FeltStore.saveGroup(edited, kind: .activity, editing: group, privacy: privacy, in: context)
        let savedPolicy = try SensitiveJournalPolicy.load(in: context)
        #expect(savedPolicy.conceals(groupID: group.id) && entry.content.isPrivate == true)
        #expect(item.group == edited.name && entry.content.activities.first?.group == "Audit group")
        #expect(historicalEntry.content.isPrivate == true && !savedPolicy.hides(formerItem, unlocked: false))
    }

    @Test func addingAPlacementToACustomSensitiveGroupPermanentlyProtectsEarlierEntries() throws {
        let container = try FeltStore.makeContainer(inMemory: true)
        let context = container.mainContext
        try FeltStore.seedDefinitions(in: context)
        let health = try #require(StarterTrackingCatalogue.bundled.groups.first { $0.key == "health" })
        let places = try #require(StarterTrackingCatalogue.bundled.groups.first { $0.key == "places" })
        let gym = try #require(StarterTrackingCatalogue.items(in: health).first { $0.name == "Gym" })
        let otherPlace = try #require(StarterTrackingCatalogue.items(in: places).first { $0.id != gym.id })
        try FeltStore.enableCatalogueGroup(health, itemIDs: [gym.id], in: context)
        let definition = try #require(context.fetch(FetchDescriptor<TrackingDefinition>()).first { $0.name == "Gym" && !$0.isArchived })
        let entry = try FeltStore.saveEntry(.init(note: "Earlier gym note", activities: [definition.activityObservation()]), in: context)
        try FeltStore.enableCatalogueGroup(places, itemIDs: [otherPlace.id], in: context)
        let group = try #require(context.fetch(FetchDescriptor<TrackingGroup>()).first { $0.name == places.name })
        try FeltStore.saveGroup(group.content, kind: .activity, editing: group,
                                privacy: .init(sensitive: true, concealed: false), in: context)
        #expect(entry.content.isPrivate != true)

        // The optional group isn't sensitive by default, but its new shared placement is private.
        try FeltStore.enableCatalogueGroup(places, itemIDs: [gym.id], in: context)
        #expect(entry.content.isPrivate == true)
        try FeltStore.saveGroup(group.content, kind: .activity, editing: group,
                                privacy: .init(sensitive: false, concealed: false), in: context)
        let policy = try SensitiveJournalPolicy.load(in: context)
        #expect(!policy.hides(definition, unlocked: false))
        #expect(!policy.allows(entry.content, on: .journal))
        #expect(!policy.allows(entry.content, on: .export, unlocked: true))
    }

    @Test func renamingAMeasurementToASensitiveNameDoesNotUnprotectItsHistoryLater() throws {
        let container = try FeltStore.makeContainer(inMemory: true)
        let context = container.mainContext
        var definitionContent = DefinitionContent(kind: .measurement, name: "Personal rating")
        let definition = try FeltStore.saveDefinition(definitionContent, in: context)
        let entry = try FeltStore.saveEntry(.init(measurements: [definition.measurementObservation(value: 3)]), in: context)
        definitionContent.name = "Libido"
        try FeltStore.saveDefinition(definitionContent, editing: definition, in: context)
        definitionContent.name = "Personal rating"
        try FeltStore.saveDefinition(definitionContent, editing: definition, in: context)
        let policy = try SensitiveJournalPolicy.load(in: context)
        #expect(entry.content.isPrivate == true)
        #expect(!policy.allows(entry.content, on: .export))
    }

    @Test func removingSensitiveClassificationThroughSyncKeepsPreviouslyHiddenHistoryPrivate() throws {
        let container = try FeltStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let group = TrackingGroup(kind: .activity, content: .init(name: "Quiet exercise"))
        context.insert(group)
        try context.save()
        let activity = try FeltStore.saveDefinition(.init(kind: .activity, name: "Walk", group: group.name), in: context)
        try FeltStore.saveGroup(group.content, kind: .activity, editing: group,
                                privacy: .init(sensitive: true, concealed: false), in: context)
        // Reproduce a journal from a build that classified a row dynamically without sealing it.
        let entry = try FeltStore.saveEntry(.init(activities: [activity.activityObservation()]), in: context)
        let previousPolicy = try SensitiveJournalPolicy.load(in: context)
        #expect(entry.content.isPrivate != true && !previousPolicy.allows(entry.content, on: .export))
        let name = FeltCloudRecord.key("privacy", group.id)
        let before = try #require(FeltCloudRecord.snapshots(FeltStore.makeBackup(in: context))[name])
        let record = FeltCloudRecord.privacy(.init(group: group.id, isSensitive: false, concealsLogging: false))
        let skipped = try FeltStore.applyCloudChanges([.init(name: name, before: before.digest, record: record)], in: context)
        let updated = try SensitiveJournalPolicy.load(in: context)
        #expect(skipped.isEmpty && !updated.isSensitive(groupID: group.id))
        #expect(entry.content.isPrivate == true && !updated.allows(entry.content, on: .export))
    }

    @Test func privateMeasurementAndHealthWriteEligibilityStaySeparate() throws {
        let container = try FeltStore.makeContainer(inMemory: true)
        let context = container.mainContext
        try FeltStore.seedDefinitions(in: context)
        let definitions = try context.fetch(FetchDescriptor<TrackingDefinition>())
        let libido = try #require(definitions.first { $0.kind == .measurement && $0.name == "Libido" })
        let policy = try SensitiveJournalPolicy.load(in: context)
        let entry = EntryContent(measurements: [libido.measurementObservation(value: 0)])
        #expect(policy.hides(libido, unlocked: false))
        #expect(policy.allows(entry, on: .statistics, unlocked: true))
        #expect(!policy.allows(entry, on: .export))
        #expect(!policy.canSendSexualActivity(entry))
        let sexual = try #require(StarterTrackingCatalogue.bundled.groups.first { $0.key == "sexual-wellbeing" })
        let sex = try #require(StarterTrackingCatalogue.itemsByKey["activity.sex"])
        let masturbation = try #require(StarterTrackingCatalogue.itemsByKey["activity.masturbation"])
        try FeltStore.enableCatalogueGroup(sexual, itemIDs: [sex.id, masturbation.id], in: context)
        try FeltStore.enableCatalogueGroup(sexual, itemIDs: [sex.id, masturbation.id], in: context)
        let choices = try context.fetch(FetchDescriptor<TrackingDefinition>()).filter { $0.group == sexual.name }
        let index = try SensitiveJournalPolicy.load(in: context)
        #expect(choices.count == 2)
        #expect(index.canSendSexualActivity(EntryContent(activities: choices.map { $0.activityObservation() })))
        #expect(!index.canSendSexualActivity(EntryContent(activities: choices.filter { $0.id == masturbation.id }.map { $0.activityObservation() })))
    }

    @Test func upgradingAnExistingRomanceGroupProtectsHistoryInPlace() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "journal.store")
        let activityID = UUID()
        let entryID = try writePreviousJournal(to: url, activityID: activityID)

        let container = try FeltStore.makeContainer(storeURL: url)
        let context = container.mainContext
        try FeltStore.seedDefinitions(in: context)
        let item = try #require(context.fetch(FetchDescriptor<TrackingDefinition>()).first { $0.id == activityID })
        let entry = try #require(context.fetch(FetchDescriptor<JournalEntry>()).first)
        #expect(item.name == "Our date" && item.icon == "🌹")
        #expect(entry.id == entryID && entry.content.isPrivate == true)
        #expect(entry.activities.map(\.id) == [activityID])
        #expect(entry.content.note == "Kept intact")
        let count = try context.fetchCount(FetchDescriptor<TrackingDefinition>())
        try FeltStore.seedDefinitions(in: context)
        #expect(try context.fetchCount(FetchDescriptor<TrackingDefinition>()) == count)
    }

    private func writePreviousJournal(to url: URL, activityID: UUID) throws -> UUID {
        let schema = Schema(versionedSchema: FeltSchemaV3.self)
        let configuration = ModelConfiguration("Felt", schema: schema, url: url, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let context = container.mainContext
        let preferences = TrackingPreferences()
        preferences.markSeedRevision(5)
        context.insert(preferences)
        let group = TrackingGroup(id: StarterTrackingCatalogue.id(for: "group.romance"),
                                  kind: .activity, content: .init(name: "Romance"))
        context.insert(group)
        let date = TrackingDefinition(id: activityID, content: .init(kind: .activity, name: "Our date", icon: "🌹", group: group.name))
        context.insert(date)
        let saved = try FeltStore.saveEntry(EntryContent(note: "Kept intact", activities: [date.activityObservation()]), in: context)
        return saved.id
    }

    @Test func associationsUseObservedPairsAndCompatibleScales() {
        let activity = ActivityObservation(id: UUID(), name: "Activity", icon: "heart", colorHex: "", group: "Group", note: "")
        let id = UUID()
        let scale = MeasurementConfiguration(min: 0, max: 10)
        let measurement = MeasurementObservation(id: id, name: "Rating", icon: "scope", colorHex: "", value: 1, configuration: scale)
        let pairs: [EntryContent] = (1...3).map { score in
            let mood = MoodSnapshot(id: UUID(), name: "Mood", icon: "", colorHex: "", score: score)
            var recorded = measurement
            recorded.value = Double(score * 2)
            return EntryContent(mood: mood, activities: score > 1 ? [activity] : [], measurements: [recorded])
        }
        let result = JournalAnalytics.moodCorrelation(series: .init(measurement), in: pairs)
        #expect(result.count == 3)
        #expect(abs((result.coefficient ?? 0) - 1) < 0.0001)
        let grouped = JournalAnalytics.moodGroups(activityID: activity.id, in: pairs)
        #expect(grouped.with == [2, 3] && grouped.without == [1])
    }
}
