import Foundation
import SwiftData
import Testing
@testable import Felt

@MainActor
struct TrackingCatalogueTests {
    // The request baseline is kept independently of the bundled JSON, so an
    // accidental catalogue edit cannot make a missing option pass the test.
    private let required: [String: String] = [
        "Sleep": "Good sleep|Medium sleep|Bad sleep|Sleep early|Sleep late|Woke up early|Slept in|Nap|Insomnia|Restless sleep|Interrupted sleep|Nightmares|Good dreams|No sleep|Overslept|Felt rested",
        "Health": "Exercise|Eat healthy|Drink water|Walk|Sport|Gym|Run|Cycling|Swimming|Stretching|Yoga|Rest day|Took medication|Took vitamins|Medical appointment|Feeling ill|Headache|Physical pain|Fatigue",
        "Hobbies": "Movies|Read|Gaming|Sport|Relax|Music|Television|Programming|Drawing|Painting|Photography|Writing|Podcasts|Gardening|Baking|Crafts|Creative projects|Puzzles|Board games|Shopping|Learning something new",
        "Social": "Family|Friends|Date|Party|Go out|Partner|Alone time|Quality time|Phone call|Video call|Messaging|Social event|Met someone new|Visited someone|Had visitors|Good conversation|Argument|Social media",
        "Food": "Eat healthy|Fast food|Homemade|Restaurant|Delivery|No meat|No sweets|Breakfast|Lunch|Dinner|Snacks|Takeaway|Cooking|Meal preparation|Skipped meal|Ate regularly|Ate too much|Ate too little|Sweet treats|Coffee|Tea|Energy drink|Alcohol|Good meal",
        "Chores": "Cleaning|Laundry|Shopping|Washing dishes|Tidying|Vacuuming|Dusting|Changing bedding|Taking out rubbish|Cooking|Errands|Organising|Decluttering|Home maintenance|Paying bills",
        "Better Me": "Meditation|Mindfulness|Journaling|Self-care|Therapy|Gratitude|Positive affirmations|Personal development|Learning|Helping others|Kindness|Relaxation|Time outdoors|Took a break|Practised a skill|Set boundaries|Asked for help|Personal achievement|Brush teeth|Shower|No social media|Reduced screen time",
        "Productivity": "Start early|Make list|Focus|Take a break|Work|Study|University|Lectures|Coursework|Programming|Meetings|Exams|Planning|Completed tasks|Finished project|Productive|Procrastinating|Distracted|Unproductive|Missed deadline|Reached deadline|Deep work",
        "Romance": "Date|Date night|Quality time|Romantic gesture|Affection|Hugging|Kissing|Intimacy|Shared activity|Meaningful conversation|Relationship milestone|Disagreement|Argument|Reconciliation|Time apart",
        "Beauty and personal care": "Haircut|Skincare|Makeup|Nails|Shower|Bath|Brush teeth|Floss|Wash hair|Shaving|Grooming|Hair styling|Moisturising|Personal care|Massage|Dressed up",
        "Places": "Home|Library|Café|Restaurant|Gym|Shops|Outdoors|Park|Cinema|Friend’s house|Family home|Partner’s house",
        "Travel": "Travelling|Holiday|Public transport|Flight|Road trip|Sightseeing",
        "University": "University|Lectures|Coursework|Studying|Exams",
        "Work": "Work|Meetings|Deep work|Worked from home|Commute|Overtime|Day off",
        "Weather": "Sunny|Clouds|Partly cloudy|Overcast|Rain|Heavy rain|Wind|Storm|Thunderstorm|Snow|Fog|Frost|Hot|Warm|Mild|Cold|Freezing|Humid",
        "Moon": "New moon|Waxing crescent|First quarter|Waxing gibbous|Full moon|Waning gibbous|Last quarter|Waning crescent",
        "Emotions": "Happy|Excited|Grateful|Relaxed|Content|Tired|Unsure|Bored|Anxious|Angry|Stressed|Sad|Desperate|Hopeful|Proud|Joyful|Amused|Playful|Loved|Affectionate|Comforted|Safe|Peaceful|Calm|Relieved|Motivated|Focused|Energetic|Inspired|Determined|Curious|Confident|Overwhelmed|Worried|Restless|Nervous|Afraid|Insecure|Lonely|Numb|Disappointed|Empty|Hopeless|Disconnected|Vulnerable|Miserable|Frustrated|Irritable|Annoyed|Resentful|Bitter|Impatient|Exhausted|Drained|Sleepy|Unmotivated|Sluggish|Confused|Guilty|Embarrassed|Ashamed|Nostalgic|Jealous|Indifferent|Surprised|Conflicted",
        "Measurements": "Sleep quality|Energy|Stress|Pain|Anxiety|Motivation|Focus|Productivity|Fatigue|Appetite|Confidence|Social energy|Irritability|Overall wellbeing|Sleep duration|Study duration|Exercise duration|Screen time|Steps|Caffeine|Flow focus",
    ]

    @Test func iconCollectionsKeepStarterChoicesAndUseDistinctAvailableGlyphs() {
        let collections = TrackingIconCollection.all
        let symbols = collections.flatMap(\.symbols)
        let emoji = collections.flatMap(\.emoji)
        let starterSymbols = StarterDefinitions.all.filter {
            $0.content.kind == .emotion || $0.content.kind == .activity
        }.map { $0.content.icon } + StarterDefinitions.groups.map { $0.content.icon }

        // A typo would silently hide a choice at runtime, so check the source lists.
        #expect(symbols.filter { FeltTrackingSymbol(rawValue: $0) == nil && !TrackingIcon.hasSymbol($0) }.isEmpty)
        #expect(emoji.filter { $0.count != 1 || !TrackingIcon.isEmoji($0) }.isEmpty)
        #expect(Set(symbols).count == symbols.count)
        #expect(Set(emoji).count == emoji.count)
        #expect(Set(collections.map(\.id)).count == collections.count)
        #expect(collections.allSatisfy { $0.symbols.count >= 3 && $0.emoji.count >= 3 })
        #expect(Set(starterSymbols).subtracting(symbols).isEmpty)
    }

    @Test func feltSymbolsAppearUnderTheirNamesAndCommonSearchTerms() {
        let collections = TrackingIconCollection.available
        let tongue = collections.flatMap { $0.matchingSymbols("tongue") }
        let coil = collections.flatMap { $0.matchingSymbols("coil") }
        #expect(tongue.contains(FeltTrackingSymbol.tongue.rawValue) && tongue.contains(FeltTrackingSymbol.tongueFace.rawValue))
        #expect(coil.contains(FeltTrackingSymbol.copperIUD.rawValue) && coil.contains(FeltTrackingSymbol.hormonalIUD.rawValue))
        #expect(TrackingIcon.label(for: FeltTrackingSymbol.copperIUD.rawValue) == "Copper IUD")
    }

    @Test func expandedIconIndexFindsSymbolsBySubject() async throws {
        let loaded = await TrackingSymbolCatalogue.load.value
        let catalogue = try #require(loaded)
        let animals = try #require(catalogue.categories.first { $0.id == "animals" })
        let food = try #require(catalogue.categories.first { $0.id == "food" })
        let allNames = Set(catalogue.categories.flatMap { catalogue.symbols(in: $0).map(\.name) })

        // Exercise the packaged resource and a subject keyword absent from the symbol name.
        #expect(allNames.count > 6_000)
        #expect(catalogue.symbols(in: animals).contains { $0.name == "teddybear" })
        #expect(catalogue.symbols(in: food).contains { $0.name == "carrot.fill" })
        let matches = catalogue.matches("pet friendly", excluding: [])
        #expect(matches.contains { $0.availableName == "teddybear" })
        #expect(!catalogue.matches("pet friendly", excluding: ["teddybear"]).contains { $0.name == "teddybear" })
    }

    @Test func everyRequiredLabelHasAValidIconAndAnAvailablePlacement() throws {
        let catalogue = StarterTrackingCatalogue.bundled
        let container = try FeltStore.makeContainer(inMemory: true)
        let context = container.mainContext
        try FeltStore.seedDefinitions(in: context)
        let (library, selection) = try libraries(in: context)
        let keys = Set(catalogue.items.map(\.key))
        #expect(keys.count == catalogue.items.count)
        #expect(Set(catalogue.items.map(\.id)).count == catalogue.items.count)
        #expect(catalogue.groups.allSatisfy { Set($0.items).isSubset(of: keys) })
        let allIcons = catalogue.items.map(\.icon) + catalogue.groups.map(\.icon)
        #expect(Set(allIcons).filter { !TrackingIcon.hasSymbol($0) }.isEmpty)
        #expect(catalogue.items.allSatisfy { $0.introduced > 0 && $0.introduced <= catalogue.version })

        for (label, list) in required {
            let kind: TrackingKind = label == "Emotions" ? .emotion : label == "Measurements" ? .measurement : .activity
            let group = catalogue.groups.first { $0.name == label }
            let items = group.map(StarterTrackingCatalogue.items(in:)) ?? catalogue.items.filter { $0.kind == kind }
            if kind == .activity { #expect(group != nil, "Missing group: \(label)") }
            for expected in list.split(separator: "|").map(String.init) {
                let preset = try #require(items.first { $0.names.contains(expected) }, "Missing \(label) / \(expected)")
                if let group {
                    if group.enabledByDefault {
                        #expect(library.isEnabled(preset, in: group), "Missing seeded placement: \(label) / \(expected)")
                    }
                } else {
                    let item = try #require(library.definition(for: preset), "Missing seeded definition: \(expected)")
                    #expect(!item.isArchived)
                    #expect(TrackingIcon.hasSymbol(item.icon))
                    if kind == .measurement { #expect(item.measurement.isValid) }
                }
            }
        }

        let sleep = try #require(selection.loggingSections(matching: "").first { $0.title == "Sleep" })
        let quality = sleep.items.filter { ["Good sleep", "Medium sleep", "Bad sleep"].contains($0.name) }
        #expect(Set(quality.map(\.id)).count == 3)
        #expect(Set(quality.map(\.icon)).count == 3)
        #expect(Set(sleep.items.prefix(8).map(\.name)).isSuperset(of: quality.map(\.name)))
        #expect(!selection.loggingSections(matching: "").contains { $0.title == "Moon" })

        for preset in catalogue.groups where !preset.enabledByDefault {
            let items = StarterTrackingCatalogue.items(in: preset)
            try FeltStore.enableCatalogueGroup(preset, itemIDs: Set(items.map(\.id)), in: context)
            let (updatedLibrary, updatedSelection) = try libraries(in: context)
            #expect(items.allSatisfy { updatedLibrary.isEnabled($0, in: preset) })
            let group = try #require(updatedLibrary.group(for: preset))
            let section = try #require(updatedSelection.loggingSections(matching: "").first { $0.id == group.id.uuidString })
            #expect(Set(section.items.map(\.id)).isSuperset(of: items.compactMap { updatedLibrary.definition(for: $0)?.id }))
        }
        let activities = try context.fetch(FetchDescriptor<TrackingDefinition>()).filter { $0.kind == .activity }
        #expect(Set(activities.map { StarterTrackingCatalogue.normalize($0.name) }).count == activities.count)
    }

    @Test func addingPartOfAGroupReusesOneDefinitionAndIsRepeatable() throws {
        let container = try FeltStore.makeContainer(inMemory: true)
        let context = container.mainContext
        try FeltStore.seedDefinitions(in: context)
        let romance = try #require(StarterTrackingCatalogue.bundled.groups.first { $0.key == "romance" })
        let quality = try #require(StarterTrackingCatalogue.itemsByKey["activity.quality-time"])
        let original = try #require(libraries(in: context).0.definition(for: quality))
        var custom = original.content
        custom.name = "Together"
        custom.icon = "⭐"
        custom.colorHex = "#123456"
        try FeltStore.saveDefinition(custom, editing: original, in: context)
        try FeltStore.enableCatalogueGroup(romance, itemIDs: [quality.id], in: context)
        let count = try context.fetchCount(FetchDescriptor<ActivityGroupMembership>())
        try FeltStore.enableCatalogueGroup(romance, itemIDs: [quality.id], in: context)
        #expect(try context.fetchCount(FetchDescriptor<ActivityGroupMembership>()) == count)
        let (library, selection) = try libraries(in: context)
        #expect(StarterTrackingCatalogue.items(in: romance).filter { library.isEnabled($0, in: romance) }.map(\.id) == [quality.id])
        let sections = selection.loggingSections(matching: "Quality time")
        let matches = sections.flatMap(\.items)
        #expect(Set(sections.map(\.title)) == ["Social", "Romance"])
        #expect(matches.count == 2)
        #expect(matches.allSatisfy { $0.id == original.id && $0.name == "Together" && $0.icon == "⭐" && $0.colorHex == "#123456" })

        var draft = EntryContent()
        selection.toggle(try #require(matches.first).id, in: &draft)
        #expect(draft.selectionIDs(for: .activity) == [original.id])
        let entry = try FeltStore.saveEntry(draft, in: context)
        #expect(entry.activities.map(\.id) == [original.id])
        selection.toggle(try #require(matches.last).id, in: &draft)
        #expect(draft.activities.isEmpty)

        let group = try #require(library.group(for: romance))
        var revised = group.content
        revised.isArchived = true
        try FeltStore.saveGroup(revised, kind: .activity, editing: group, in: context)
        try FeltStore.seedDefinitions(in: context)
        #expect(group.isArchived)
        #expect(try libraries(in: context).1.loggingSections(matching: "Quality time").map(\.title) == ["Social"])
        #expect(entry.activities.map(\.id) == [original.id])
    }

    @Test func disablingPreservesHistoryAndOnlyHidesTheChosenPlacement() throws {
        let container = try FeltStore.makeContainer(inMemory: true)
        let context = container.mainContext
        try FeltStore.seedDefinitions(in: context)
        let groups = StarterTrackingCatalogue.bundled.groups
        let health = try #require(groups.first { $0.key == "health" })
        let hobbies = try #require(groups.first { $0.key == "hobbies" })
        let sport = try #require(StarterTrackingCatalogue.itemsByKey["activity.sport"])
        let (_, initialSelection) = try libraries(in: context)
        let definition = try #require(initialSelection.available.first { $0.name == "Sport" })
        let historical = EntryContent(activities: [definition.activityObservation()])
        let entry = try FeltStore.saveEntry(historical, in: context)
        let initialMemberships = try context.fetchCount(FetchDescriptor<ActivityGroupMembership>())

        // Test both the primary placement and the secondary one, including
        // hiding the last placement and clearing the persisted choice later.
        try FeltStore.enableCatalogueGroup(health, itemIDs: [], disabling: [sport.id], in: context)
        try FeltStore.enableCatalogueGroup(health, itemIDs: [], disabling: [sport.id], in: context)
        #expect(try context.fetchCount(FetchDescriptor<ActivityGroupExclusion>()) == 1)
        let (oneGroup, oneSelection) = try libraries(in: context)
        #expect(!oneGroup.isEnabled(sport, in: health) && oneGroup.isEnabled(sport, in: hobbies))
        #expect(oneSelection.loggingSections(matching: "Sport").map(\.title) == ["Hobbies"])

        try FeltStore.enableCatalogueGroup(hobbies, itemIDs: [], disabling: [sport.id], in: context)
        let (_, noSelection) = try libraries(in: context)
        #expect(!noSelection.available.contains { $0.id == definition.id })
        #expect(noSelection.selected(historical).map(\.id) == [definition.id])
        #expect(!definition.isArchived && entry.content == historical)

        try FeltStore.enableCatalogueGroup(health, itemIDs: [sport.id], in: context)
        let (restored, restoredSelection) = try libraries(in: context)
        #expect(restored.isEnabled(sport, in: health) && !restored.isEnabled(sport, in: hobbies))
        #expect(restored.definition(for: sport)?.id == definition.id)
        #expect(restoredSelection.loggingSections(matching: "Sport").map(\.title) == ["Health"])
        #expect(try context.fetchCount(FetchDescriptor<ActivityGroupMembership>()) == initialMemberships)
    }

    @Test func migratingVersionTwoPreservesHistoryAndAdoptsTheExistingSleepID() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "journal.store")
        let (history, poorID, walkingID, habitID) = try writePreviousCatalogue(to: url)
        let container = try FeltStore.makeContainer(storeURL: url)
        let context = container.mainContext
        try FeltStore.seedDefinitions(in: context)

        let (library, selection) = try libraries(in: context)
        let poorPreset = try #require(StarterTrackingCatalogue.itemsByKey["activity.bad-sleep"])
        let poor = try #require(library.definition(for: poorPreset))
        #expect(poor.id == poorID)
        #expect(poor.name == "Bad sleep")
        #expect(selection.loggingSections(matching: "Poor sleep").flatMap(\.items).map(\.id) == [poorID])
        let walking = try #require(context.fetch(FetchDescriptor<TrackingDefinition>()).first { $0.id == walkingID })
        #expect(walking.name == "A short stroll" && walking.group == "My routines" && walking.icon == "🚶" && walking.isArchived)
        let entry = try #require(context.fetch(FetchDescriptor<JournalEntry>()).first)
        #expect(entry.content == history)
        #expect(try context.fetch(FetchDescriptor<HabitCompletion>()).map(\.habitID) == [habitID])
        let before = try context.fetchCount(FetchDescriptor<TrackingDefinition>())
        let beforeLinks = try context.fetchCount(FetchDescriptor<ActivityGroupMembership>())
        try FeltStore.seedDefinitions(in: context)
        #expect(try context.fetchCount(FetchDescriptor<TrackingDefinition>()) == before)
        #expect(try context.fetchCount(FetchDescriptor<ActivityGroupMembership>()) == beforeLinks)
    }

    @Test func aCustomBadSleepLabelDoesNotGetADuplicateFromTheLegacyRename() throws {
        let container = try FeltStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let preferences = TrackingPreferences()
        preferences.markSeedRevision(4)
        context.insert(preferences)
        let poor = TrackingDefinition(id: StarterDefinitions.identifier(3, 201),
            content: .init(kind: .activity, name: "Poor sleep", icon: "moon.zzz.fill", group: "Sleep"))
        let custom = TrackingDefinition(content: .init(kind: .activity, name: "Bad sleep", icon: "🌙", group: "Sleep"))
        context.insert(poor)
        context.insert(custom)
        try context.save()

        try FeltStore.seedDefinitions(in: context)
        let items = try context.fetch(FetchDescriptor<TrackingDefinition>()).filter { $0.kind == .activity }
        #expect(items.filter { $0.name == "Bad sleep" }.map(\.id) == [custom.id])
        #expect(poor.name == "Poor sleep" && custom.icon == "🌙")
    }

    @Test func consolidatingPlacesKeepsHistoryAndMovesOnlyTheExistingChoices() throws {
        let container = try FeltStore.makeContainer(inMemory: true)
        let context = container.mainContext
        try FeltStore.seedDefinitions(in: context)
        let preferences = try #require(context.fetch(FetchDescriptor<TrackingPreferences>()).first)
        preferences.markSeedRevision(6)
        let groups = try context.fetch(FetchDescriptor<TrackingGroup>())
        let legacy = try #require(groups.first { $0.name == "Travel and places" })
        let oldWeather = try #require(groups.first { $0.name == "Environment" })
        let places = try #require(groups.first { $0.name == "Places" })
        let travel = try #require(groups.first { $0.name == "Travel" })
        for group in [legacy, oldWeather] {
            var original = group.content
            original.isArchived = false
            group.apply(original)
        }
        // Match a version-six store where some Places choices were already enabled
        // and Travel had been customised after importing it.
        var editedTravel = travel.content
        editedTravel.name = "Trips"
        editedTravel.icon = "tram.fill"
        travel.apply(editedTravel)
        let definitions = try context.fetch(FetchDescriptor<TrackingDefinition>())
        let home = try #require(definitions.first { $0.name == "Home" })
        let travelling = try #require(definitions.first { $0.name == "Travelling" })
        let holiday = try #require(definitions.first { $0.name == "Holiday" })
        let rain = try #require(definitions.first { $0.name == "Rain" })
        for (item, group) in [(home, legacy), (travelling, legacy), (holiday, legacy), (rain, oldWeather)] {
            var content = item.content
            content.group = group.name
            item.apply(content)
        }
        let oldUniversity = TrackingDefinition(id: StarterDefinitions.identifier(3, 1101),
            content: .init(kind: .activity, name: "University", icon: "mappin.circle.fill", isFavorite: true, group: legacy.name))
        let university = try #require(definitions.first { $0.id == StarterDefinitions.identifier(3, 101) })
        let work = try #require(definitions.first { $0.name == "Work" })
        let transportPreset = try #require(StarterTrackingCatalogue.itemsByKey["activity.public-transport"])
        let transport = TrackingDefinition(id: transportPreset.id, content: transportPreset.content(order: 3000, group: places.name))
        context.insert(oldUniversity)
        context.insert(transport)
        for item in [travelling, holiday, work, university] {
            context.insert(ActivityGroupMembership(definitionID: item.id, groupID: places.id))
        }
        let content = EntryContent(activities: [home, oldUniversity, travelling, rain, transport].map { $0.activityObservation() })
        let entry = try FeltStore.saveEntry(content, in: context)

        try FeltStore.seedDefinitions(in: context)

        let (_, selection) = try libraries(in: context)
        let sections = selection.loggingSections(matching: "")
        #expect(sections.first { $0.title == "Places" }?.items.map(\.id) == [home.id])
        #expect(Set(sections.first { $0.title == "Trips" }?.items.map(\.id) ?? []) == [travelling.id, holiday.id, transport.id])
        #expect(sections.first { $0.title == "Weather" }?.items.contains { $0.id == rain.id } == true)
        #expect(selection.loggingSections(matching: "University").flatMap(\.items).map(\.id) == [university.id])
        #expect(oldUniversity.isArchived && university.isFavorite)
        #expect(legacy.isArchived && oldWeather.isArchived && travel.icon == "tram.fill")
        #expect(entry.content == content)
        let count = try context.fetchCount(FetchDescriptor<ActivityGroupMembership>())
        try FeltStore.seedDefinitions(in: context)
        #expect(try context.fetchCount(FetchDescriptor<ActivityGroupMembership>()) == count)
    }

    @Test func aReusableTemplateDoesNotChangeSavedNotes() throws {
        let container = try FeltStore.makeContainer(inMemory: true)
        let context = container.mainContext
        try FeltStore.saveWritingTemplate(name: "  Weekly review  ", text: "What changed?", editing: nil, in: context)
        let template = try #require(context.fetch(FetchDescriptor<JournalWritingTemplate>()).first)
        #expect(template.name == "Weekly review")
        let entry = try FeltStore.saveEntry(EntryContent(note: template.text), in: context)
        try FeltStore.saveWritingTemplate(name: template.name, text: "What helped?", editing: template, in: context)
        try FeltStore.removeWritingTemplate(template, in: context)
        #expect(try context.fetchCount(FetchDescriptor<JournalWritingTemplate>()) == 0)
        #expect(entry.content.note == "What changed?")
    }

    private func libraries(in context: ModelContext) throws -> (TrackingCatalogueLibrary, TrackingSelection) {
        let definitions = try context.fetch(FetchDescriptor<TrackingDefinition>(sortBy: [SortDescriptor(\.sortOrder)]))
        let groups = try context.fetch(FetchDescriptor<TrackingGroup>())
        let bindings = try context.fetch(FetchDescriptor<TrackingCatalogueBinding>())
        let memberships = try context.fetch(FetchDescriptor<ActivityGroupMembership>())
        let exclusions = try context.fetch(FetchDescriptor<ActivityGroupExclusion>())
        return (TrackingCatalogueLibrary(definitions: definitions, groups: groups, bindings: bindings,
                                         memberships: memberships, exclusions: exclusions),
                TrackingSelection(kind: .activity, definitions: definitions, groups: groups, memberships: memberships,
                                  bindings: bindings, exclusions: exclusions))
    }

    private func writePreviousCatalogue(to url: URL) throws -> (EntryContent, UUID, UUID, UUID) {
        let schema = Schema(versionedSchema: FeltSchemaV2.self)
        let config = ModelConfiguration("Felt", schema: schema, url: url, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext
        let preferences = TrackingPreferences()
        preferences.markSeedRevision(4)
        context.insert(preferences)
        let poorID = StarterDefinitions.identifier(3, 201)
        let walkingID = StarterDefinitions.identifier(3, 301)
        let poor = TrackingDefinition(id: poorID, content: .init(kind: .activity, name: "Poor sleep", icon: "moon.zzz.fill", group: "Sleep"))
        let walking = TrackingDefinition(id: walkingID, content: .init(kind: .activity, name: "A short stroll", icon: "🚶", isArchived: true, group: "My routines"))
        context.insert(poor)
        context.insert(walking)
        let habit = Habit(name: "Walk")
        context.insert(habit)
        context.insert(HabitCompletion(habitID: habit.id, day: .now, calendar: .current))
        let history = EntryContent(activities: [poor.activityObservation(), walking.activityObservation()])
        _ = try FeltStore.saveEntry(history, in: context)
        return (history, poorID, walkingID, habit.id)
    }
}
