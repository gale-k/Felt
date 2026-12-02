import PhotosUI
import SwiftData
import SwiftUI

enum EntryIntent {
    case mood, note, activity, measurement

    fileprivate static func forContent(_ content: EntryContent) -> Self {
        if content.mood != nil { return .mood }
        if !content.title.isEmpty || !content.note.isEmpty { return .note }
        return content.activities.isEmpty && content.emotions.isEmpty ? .measurement : .activity
    }
}

struct EntryComposerRequest: Identifiable {
    let id = UUID()
    fileprivate let intent: EntryIntent
    fileprivate let content: EntryContent
    // Keep the original snapshot in content, without retaining a deletable SwiftData model.
    fileprivate let isEditing: Bool

    static func new(intent: EntryIntent = .mood, date: Date = .now, mood: MoodSnapshot? = nil) -> Self {
        var content = EntryContent()
        content.occurredAt = date
        content.mood = mood
        return Self(intent: intent, content: content, isEditing: false)
    }

    static func edit(entry: JournalEntry) -> Self {
        let content = entry.content
        return Self(intent: .forContent(content), content: content, isEditing: true)
    }

    static func duplicate(entry: JournalEntry) -> Self {
        var content = entry.content
        content.entryID = UUID()
        return Self(intent: .forContent(content), content: content, isEditing: false)
    }
}

private enum ComposerSheet: Identifiable {
    case definition(DefinitionEditorRequest)
    case writing
    case measurement(MeasurementSelection)
    case catalogue
    case activityLibrary

    var id: String {
        switch self {
        case .definition(let request): request.id.uuidString
        case .writing: "writing"
        case .measurement(let measurement): measurement.id.uuidString
        case .catalogue: "catalogue"
        case .activityLibrary: "activityLibrary"
        }
    }
}

struct EntryComposer: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicType
    @Environment(\.modelContext) private var context
    @Environment(\.timeZone) private var timeZone
    @Environment(\.sensitivePolicy) private var privacy
    @Environment(PrivateJournalAccess.self) private var privateAccess
    @AppStorage("felt.logging.emotionSubgroups") private var emotionSubgroups = false
    @Query(sort: \TrackingDefinition.sortOrder) private var definitions: [TrackingDefinition]
    @Query(sort: \TrackingGroup.sortOrder) private var groups: [TrackingGroup]
    @Query private var libraryBindings: [TrackingCatalogueBinding]
    @Query private var memberships: [ActivityGroupMembership]
    @Query private var catalogueExclusions: [ActivityGroupExclusion]
    @Query private var preferences: [TrackingPreferences]
    @Query private var recentEntries: [JournalEntry]

    private let request: EntryComposerRequest
    @State private var search = ""
    @State private var showsConcealedGroups = false
    @FocusState private var searchFocused: Bool
    @State private var scrollRequest: String?
    @State private var inlineMeasurement: MeasurementSelection?
    @State private var editingSlider: UUID?
    @State private var content: EntryContent
    @State private var tagsText: String
    @State private var showsWriting: Bool
    @State private var recording = false
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var showsMeasurements: Bool
    @State private var showsObservationDetails = false
    @State private var usage = TrackingUsage()
    @State private var showsDetails = false
    @State private var showsMoreMoods = false
    @State private var activeSheet: ComposerSheet?
    @State private var pendingDraft: EntryContent?
    @State private var showsDraftPrompt = false
    @State private var canWriteDraft = false
    @State private var triedDraftLoad = false
    @State private var committed = false
    @State private var failedToSaveDraft = false
    @State private var draftSaveConflict = false
    @State private var problem: String?

    init(request: EntryComposerRequest) {
        self.request = request
        switch request.intent {
        case .note: _scrollRequest = State(initialValue: "writing")
        case .measurement: _scrollRequest = State(initialValue: "measurements")
        default: _scrollRequest = State(initialValue: nil)
        }
        _content = State(initialValue: request.content)
        _tagsText = State(initialValue: request.content.tags.joined(separator: ", "))
        _showsWriting = State(initialValue: request.intent == .note || !request.content.note.isEmpty ||
            !request.content.title.isEmpty || request.content.attachments?.isEmpty == false)
        _showsMeasurements = State(initialValue: request.intent == .measurement || !request.content.measurements.isEmpty)
        // Ranking only needs recent committed entries. Historical storage never
        // needs a full scan when opening or changing a draft.
        var recent = FetchDescriptor<JournalEntry>(sortBy: [SortDescriptor(\.occurredAt, order: .reverse)])
        recent.fetchLimit = 80
        _recentEntries = Query(recent)
    }

    var body: some View {
        NavigationStack {
            Group {
                if needsPrivateAccess {
                    PrivateRecordsLocked()
                } else {
                    loggingPage
                        #if os(iOS)
                        // The catalogue owns its search keyboard while it covers
                        // the logger. Keep the underlying group layout in place.
                        .ignoresSafeArea(activeSheet?.id == ComposerSheet.catalogue.id ? .keyboard : [], edges: .bottom)
                        #endif
                }
            }
            .background(FeltTheme.canvas)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(request.isEditing ? "edit entry." : "log")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                        .disabled(recording)
                        .accessibilityIdentifier("composer.close")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .buttonStyle(.borderedProminent)
                        .disabled(!canSave || committed || recording)
                        .accessibilityIdentifier("composer.save")
                }
            }
            .tint(FeltTheme.identity)
            .interactiveDismissDisabled(recording)
            .sheet(item: $activeSheet) { sheet in
                Group {
                    switch sheet {
                    case .definition(let request):
                        DefinitionEditor(request: request, onSaved: refreshPendingTracking)
                    case .writing:
                        ExpandedJournalEditor(note: $content.note)
                    case .measurement(let selection):
                        MeasurementValueEditor(selection: selection, onSave: recordMeasurement)
                    case .catalogue:
                        StarterGroupCatalogue()
                    case .activityLibrary:
                        activityLibrary
                    }
                }
                .modifier(PrivateScreenCover())
            }
            .alert("Continue your draft?", isPresented: $showsDraftPrompt) {
                Button("Continue Draft") { resumeDraft() }
                Button("Discard Draft", role: .destructive) { discardDraft() }
                Button("Close", role: .cancel) { dismiss() }
            } message: {
                Text("There’s an unfinished entry saved on this device.")
            }
            .alert("Felt", isPresented: Binding(
                get: { problem != nil },
                set: { if !$0 { problem = nil } }
            )) {
                if draftSaveConflict {
                    Button("Save as Separate Entry") { save(asSeparateEntry: true) }
                }
                Button(draftSaveConflict ? "Keep Editing" : "OK", role: .cancel) {
                    draftSaveConflict = false
                    if committed { dismiss() }
                }
            } message: {
                Text(problem ?? "")
            }
            .task { loadDraftIfNeeded() }
            .task(id: recentEntries.map(\.modifiedAt)) { refreshUsage() }
            .task(id: selectedPhoto) { await importPhoto(selectedPhoto) }
            .onChange(of: privateAccess.isUnlocked) { _, unlocked in
                refreshUsage()
                if !unlocked {
                    showsConcealedGroups = false
                    search = ""
                    activeSheet = nil
                    inlineMeasurement = nil
                }
            }
            .onChange(of: content) { _, _ in
                // Keep protection once a draft has held sensitive details.
                if content.isPrivate != true && privacy.containsSensitiveContent(content) { content.isPrivate = true }
                storeDraft()
            }
            .onChange(of: tagsText) { _, value in content.tags = Self.tags(in: value) }
        }
        .modifier(PrivateScreenCover())
        .onDisappear { FeltStore.releaseDraft(for: request.id) }
        #if os(macOS)
        .frame(minWidth: 550, minHeight: 590)
        #endif
    }

    private var loggingPage: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    moodSection.id("mood")
                    HStack(spacing: 6) {
                        loggingSearch
                        PrivateAccessButton().labelStyle(.iconOnly).frame(minWidth: 44, minHeight: 44)
                    }
                    if privateAccess.isUnlocked && privacy.hasConcealedGroups {
                        Toggle("Show concealed groups", isOn: $showsConcealedGroups).font(.subheadline)
                    }
                    // Lay out the group sections with the other scroll targets.
                    // Nesting the tile grids in a lazy stack can stall scrolling.
                    selectionSections
                    if searchTerm.isEmpty {
                        Divider().overlay(FeltTheme.rule)
                        measurementSection.id("measurements")
                        Divider().overlay(FeltTheme.rule)
                        writingSection.id("writing")
                        Divider().overlay(FeltTheme.rule)
                        detailsSection
                    }
                }
                .frame(maxWidth: 760)
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity)
            }
            .task(id: scrollRequest) {
                // Jump once for the shortcut. The keyboard can then resize
                // the scroll view without a bound position fighting it.
                if let scrollRequest { proxy.scrollTo(scrollRequest, anchor: .top) }
            }
        }
    }

    private var needsPrivateAccess: Bool { !privateAccess.isUnlocked && privacy.containsSensitiveContent(content) }
    private var canSave: Bool { pendingDraft == nil && selectedPhoto == nil && !needsPrivateAccess && content.hasContent }

    private func refreshUsage() {
        usage = TrackingUsage(entries: recentEntries.filter {
            privacy.allows($0.content, on: .journal, unlocked: privateAccess.isUnlocked, readable: $0.historyIsReadable)
        })
    }

    private var moodSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("How are you feeling?")
                .font(.system(.title2, design: .serif, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            if let selected = content.mood {
                HStack(spacing: 10) {
                    MoodGlyph(score: selected.score, colorHex: selected.colorHex, icon: selected.icon, size: 32)
                        .accessibilityHidden(true)
                    Text(selected.name)
                        .font(.headline)
                    Spacer()
                    Button("Clear", role: .destructive) { content.mood = nil }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Clear selected mood")
                }
            }
            if regularMoods.isEmpty && otherMoods.isEmpty {
                Text("Add or restore a mood in Settings to log a mood.")
                    .foregroundStyle(.secondary)
            } else {
                if dynamicType.isAccessibilitySize {
                    moodList
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 4) {
                            ForEach(regularMoods) { mood in
                                moodButton(mood, compact: true)
                            }
                        }
                        moodList
                    }
                }

                if !otherMoods.isEmpty {
                    DisclosureGroup("More moods", isExpanded: $showsMoreMoods) {
                        ForEach(otherMoods) { mood in
                            moodButton(mood, compact: false)
                        }
                    }
                }
            }
        }
    }

    private var moodList: some View {
        VStack(spacing: 8) {
            ForEach(regularMoods) { mood in
                moodButton(mood, compact: false)
            }
        }
    }

    private var regularMoods: [TrackingDefinition] {
        // Lead with one mood in each underlying category, preferring the default when it is present.
        let candidates = activeDefinitions(for: .mood)
        return MoodCategory.allCases.reversed().compactMap { category in
            let moods = candidates.filter { $0.category == category }
            return moods.first { $0.name == category.name } ?? moods.first
        }
        .sorted { $0.sortOrder < $1.sortOrder }
    }

    private var otherMoods: [TrackingDefinition] {
        let regularIDs = Set(regularMoods.map(\.id))
        let more = activeDefinitions(for: .mood).filter { !regularIDs.contains($0.id) }
        return more.filter(\.isFavorite) + more.filter { !$0.isFavorite }
    }

    private func moodButton(_ mood: TrackingDefinition, compact: Bool) -> some View {
        let isSelected = content.mood?.id == mood.id
        let color = mood.colorHex.isEmpty ? mood.category.colorHex : mood.colorHex
        let isPrimaryMood = compact || regularMoods.contains { $0.id == mood.id }
        return Button {
            // An untouched selection preserves its historical snapshot even if the definition was edited.
            if !isSelected { content.mood = mood.moodSnapshot() }
        } label: {
            if compact {
                VStack(spacing: 5) {
                    MoodGlyph(score: mood.category.score, colorHex: color, icon: mood.icon, size: 38)
                        .accessibilityHidden(true)
                    Text(mood.name)
                        .font(.caption)
                        .fixedSize(horizontal: true, vertical: false)
                }
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, minHeight: 66)
                .background(isSelected ? FeltTheme.identity.opacity(0.15) : .clear, in: RoundedRectangle(cornerRadius: 12))
            } else {
                HStack(spacing: 10) {
                    MoodGlyph(score: mood.category.score, colorHex: color, icon: mood.icon, size: 32)
                        .accessibilityHidden(true)
                    Text(mood.name)
                    Spacer()
                    if isSelected { Image(systemName: "checkmark").accessibilityHidden(true) }
                }
                .frame(minHeight: 44)
            }
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(isPrimaryMood ? "composer.mood.\(mood.category.score)" : "composer.mood.\(mood.id)")
    }

    private var writingSection: some View {
        DisclosureGroup("Writing and attachments", isExpanded: Binding {
            showsWriting
        } set: { expanded in
            if !recording { showsWriting = expanded }
        }) {
            VStack(alignment: .leading, spacing: 10) {
                TextField("Title", text: $content.title)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("composer.title")
                TextField("Write a note…", text: $content.note, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(3...10)
                    .accessibilityIdentifier("composer.note")
                HStack {
                    Button("Expand editor", systemImage: "arrow.up.left.and.arrow.down.right") {
                        activeSheet = .writing
                    }
                    JournalTemplateMenu(note: $content.note)
                }
                .buttonStyle(.borderless)
                JournalAttachments(items: $content.attachments, recording: $recording, photo: $selectedPhoto,
                                   previewsRequireUnlock: privacy.containsSensitiveContent(content))
            }
            .padding(.top, 9)
        }
        .font(.subheadline)
    }

    private var searchTerm: String { search.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var loggingSearch: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").accessibilityHidden(true)
            TextField("Search emotions and activities", text: $search,
                      prompt: Text("Search emotions and activities").foregroundStyle(FeltTheme.mutedInk))
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                .focused($searchFocused)
                .onSubmit { searchFocused = false }
                .accessibilityIdentifier("composer.search")
            if !search.isEmpty {
                Button {
                    search = ""
                    searchFocused = false
                } label: {
                    Image(systemName: "xmark.circle.fill").frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
                .accessibilityIdentifier("composer.search.clear")
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, search.isEmpty ? 12 : 0)
        .frame(minHeight: 44)
        .background(FeltTheme.surface, in: .rect(cornerRadius: 12))
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(FeltTheme.rule) }
        .disabled(recording)
    }

    @ViewBuilder
    private var selectionSections: some View {
        let emotions = TrackingSelection(kind: .emotion, definitions: definitions, groups: groups, bindings: libraryBindings)
        let visibleDefinitions = definitions.filter { !privacy.hides($0, unlocked: privateAccess.isUnlocked, showConcealed: showsConcealedGroups) }
        let visibleGroups = groups.filter { group in
            (privateAccess.isUnlocked || !privacy.isSensitive(groupID: group.id))
                && (showsConcealedGroups || !privacy.conceals(groupID: group.id))
        }
        let activities = TrackingSelection(kind: .activity, definitions: visibleDefinitions, groups: visibleGroups,
                                           memberships: memberships, bindings: libraryBindings, exclusions: catalogueExclusions)
        let activitySections = activities.loggingSections(matching: searchTerm)
        let emotionMatches = emotions.matching(emotions.available, query: searchTerm)
        let searching = !searchTerm.isEmpty
        if !searching || !emotionMatches.isEmpty {
            if emotionSubgroups && !searching {
                Text("Emotions").font(.headline).accessibilityAddTraits(.isHeader)
                ForEach(emotions.loggingSections(matching: "")) { section in
                    grouped(section, library: emotions)
                }
            } else {
                let preferred = emotions.quickItems(source: .suggested, usage: usage)
                let preferredIDs = Set(preferred.map(\.id))
                let items = searching ? emotionMatches : preferred + emotions.available.filter { !preferredIDs.contains($0.id) }
                let section = LoggingSection(id: "emotions", title: "Emotions", icon: "heart",
                                             groupName: "", items: items)
                grouped(section, library: emotions, limit: 15)
            }
        }
        if !searching || !activitySections.isEmpty {
            Button("Edit activities", systemImage: "pencil") {
                searchFocused = false
                activeSheet = .activityLibrary
            }
            .buttonStyle(.borderless)
            .frame(minHeight: 44)
            .accessibilityIdentifier("composer.editActivities")
        }
        ForEach(activitySections) { section in
            grouped(section, library: activities)
        }
        if searching, emotionMatches.isEmpty, activitySections.isEmpty {
            ContentUnavailableView.search(text: searchTerm)
        }
        if !searching {
            Button("Add Group", systemImage: "folder.badge.plus") { activeSheet = .catalogue }
                .buttonStyle(.borderless)
                .frame(minHeight: 44)
                .accessibilityIdentifier("composer.catalogue")
            unavailableSelections(emotions)
            unavailableSelections(activities)
            if !content.emotions.isEmpty || !content.activities.isEmpty {
                observationDetailsSection
            }
        }
    }

    private func grouped(_ section: LoggingSection, library: TrackingSelection, limit: Int = 8) -> some View {
        let settings = configuration(for: library.kind)
        return LoggingGroup(section: section, library: library, usage: usage, style: settings.style,
                            selected: content.selectionIDs(for: library.kind), searching: !searchTerm.isEmpty,
                            initiallyCollapsed: library.kind == .emotion && settings.startsCollapsed, limit: limit,
                            onToggle: { library.toggle($0, in: &content) }, onEdit: editTracking) {
            let order = (definitions.filter { $0.kind == library.kind }.map(\.sortOrder).max() ?? -1) + 1
            activeSheet = .definition(.init(content: .init(kind: library.kind, sortOrder: order, group: section.groupName)))
        }
    }

    private var activityLibrary: some View {
        NavigationStack {
            DefinitionCollection(kind: .activity, onSaved: refreshPendingTracking)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Done") { activeSheet = nil }
                            .accessibilityIdentifier("composer.editActivities.done")
                    }
                }
        }
        #if os(macOS)
        .frame(minWidth: 470, minHeight: 480)
        #endif
    }

    private func editTracking(_ definition: TrackingDefinition) {
        guard !privacy.hides(definition, unlocked: privateAccess.isUnlocked, showConcealed: showsConcealedGroups) else { return }
        searchFocused = false
        activeSheet = .definition(.init(content: definition.content, definition: definition))
    }

    private func refreshPendingTracking(_ definition: TrackingDefinition) {
        // A new draft uses the latest label and icon but keeps the user's note or
        // intensity. An existing entry still owns its historical snapshots.
        guard !request.isEditing else { return }
        let color = definition.colorHex.isEmpty
            ? groups.first { $0.kind == definition.kind && $0.name == definition.group }?.colorHex
            : definition.colorHex
        if let index = content.activities.firstIndex(where: { $0.id == definition.id }) {
            let note = content.activities[index].note
            content.activities[index] = definition.activityObservation(note: note, resolvedColor: color)
        } else if let index = content.emotions.firstIndex(where: { $0.id == definition.id }) {
            let intensity = content.emotions[index].intensity
            content.emotions[index] = definition.emotionObservation(intensity: intensity, resolvedColor: color)
        }
    }

    @ViewBuilder
    private func unavailableSelections(_ library: TrackingSelection) -> some View {
        let available = Set(library.available.map(\.id))
        let items = library.selected(content).filter { !available.contains($0.id) }
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 7) {
                Text("Previously selected \(library.kind.selectionTitle.lowercased())").font(.subheadline.weight(.medium))
                SelectableTrackingItems(options: items, selectedIDs: Set(items.map(\.id)), style: .pills,
                                        identifierPrefix: "composer.retained.\(library.kind.rawValue)", labelPrefix: "Remove") {
                    content.removeSelection($0, for: library.kind)
                }
            }
        }
    }

    private func configuration(for kind: TrackingKind) -> SelectionConfiguration {
        preferences.first?.configuration(for: kind) ?? .defaults(for: kind)
    }

    private var observationDetailsSection: some View {
        VStack(alignment: .leading) {
            DisclosureGroup("Intensity and activity notes", isExpanded: $showsObservationDetails) {
                ForEach(content.emotions) { observation in
                    Menu {
                        Button("No intensity") { setIntensity(nil, for: observation.id) }
                        ForEach(1...5, id: \.self) { value in
                            Button("\(value) of 5") { setIntensity(value, for: observation.id) }
                        }
                    } label: {
                        if let value = observation.intensity {
                            Text("\(observation.name) · \(value)/5")
                        } else {
                            Text(observation.name)
                        }
                    }
                    .accessibilityHint("Set optional intensity")
                }
                ForEach($content.activities) { $observation in
                    TextField("Note for \(observation.name)", text: $observation.note)
                        .textFieldStyle(.roundedBorder)
                        .font(.subheadline)
                }
            }
        }
    }

    private var measurementSection: some View {
        let taken = Set(content.measurements.map(\.id))
        let available = activeDefinitions(for: .measurement).filter { !taken.contains($0.id) }
        let preferred = available.filter(\.isFavorite) + usage.ranked(available, byFrequency: true) + available
        var seen: Set<UUID> = []
        let quick = Array(preferred.filter { seen.insert($0.id).inserted }.prefix(4))
        let quickIDs = Set(quick.map(\.id))
        let remaining = available.filter { !quickIDs.contains($0.id) }

        return VStack(alignment: .leading) {
            DisclosureGroup("Measurements", isExpanded: $showsMeasurements) {
                if !quick.isEmpty {
                    WrappingSelectionLayout {
                        ForEach(quick) { definition in
                            Button {
                                showMeasurement(.definition(definition))
                            } label: {
                                // The disclosure row's contextual Label style can squeeze
                                // the title during the wrapping layout's ideal-size pass.
                                HStack(spacing: 7) {
                                    Image(systemName: "plus")
                                        .foregroundStyle(FeltTheme.trace)
                                        .accessibilityHidden(true)
                                    Text(definition.name)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .font(.subheadline)
                                .foregroundStyle(FeltTheme.ink)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .frame(minHeight: 44)
                                .background(FeltTheme.traceWash, in: .capsule)
                                .contentShape(.interaction, Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                if !remaining.isEmpty {
                    Menu {
                        ForEach(remaining) { definition in
                            Button(definition.name) { showMeasurement(.definition(definition)) }
                        }
                    } label: {
                        Label("Add Measurement", systemImage: "ruler")
                    }
                }
                if let inlineMeasurement {
                    inlineValue(inlineMeasurement)
                }
                ForEach(content.measurements) { observation in
                    HStack {
                        Button {
                            showMeasurement(.recorded(observation))
                        } label: {
                            Text("\(observation.name) · \(observation.formattedValue)")
                        }
                        .buttonStyle(.borderless)
                        Spacer()
                        removeButton(observation.name) {
                            content.measurements.removeAll { $0.id == observation.id }
                            if inlineMeasurement?.id == observation.id { inlineMeasurement = nil }
                        }
                    }
                }
                if quick.isEmpty && content.measurements.isEmpty {
                    Text("Add measurements in the tracking library.")
                        .font(.subheadline)
                        .foregroundStyle(FeltTheme.mutedInk)
                }
            }
        }
    }

    private func showMeasurement(_ selection: MeasurementSelection) {
        let range = selection.configuration
        if let minimum = range.min, let maximum = range.max,
           range.isValid, range.step <= maximum - minimum {
            inlineMeasurement = selection
        } else {
            activeSheet = .measurement(selection)
        }
    }

    @ViewBuilder
    private func inlineValue(_ selection: MeasurementSelection) -> some View {
        let configuration = selection.configuration
        if let minimum = configuration.min, let maximum = configuration.max {
            let recorded = content.measurements.first { $0.id == selection.id }
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(selection.name)
                    Spacer()
                    Text(recorded?.formattedValue ?? "No value")
                        .foregroundStyle(FeltTheme.mutedInk)
                }
                .font(.subheadline)
                Slider(value: Binding {
                    recorded?.value ?? minimum
                } set: { value in
                    // Slider can report its initial position when its view is built.
                    // An unchanged minimum is saved only after actual interaction.
                    if value != minimum || editingSlider == selection.id
                        || content.measurements.contains(where: { $0.id == selection.id }) {
                        recordInlineValue(value, selection: selection)
                    }
                }, in: minimum...maximum, step: configuration.step, label: {
                    Text(selection.name)
                }, minimumValueLabel: {
                    Text(minimum.formatted()).font(.caption)
                }, maximumValueLabel: {
                    Text(maximum.formatted()).font(.caption)
                }, onEditingChanged: { editing in
                    if editing {
                        editingSlider = selection.id
                    } else if editingSlider == selection.id {
                        editingSlider = nil
                        if !content.measurements.contains(where: { $0.id == selection.id }) {
                            recordInlineValue(minimum, selection: selection)
                        }
                    }
                })
                Button("Enter value") {
                    activeSheet = .measurement(recorded.map(MeasurementSelection.recorded) ?? selection)
                }
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("composer.measurement.exact")
            }
            .padding(12)
            .background(FeltTheme.surface, in: .rect(cornerRadius: 12))
        }
    }

    private func recordInlineValue(_ value: Double, selection: MeasurementSelection) {
        if var recorded = content.measurements.first(where: { $0.id == selection.id }) {
            // SwiftUI can write the displayed value back while reconciling the
            // slider. An identical reading is not a draft change.
            guard recorded.value != value else { return }
            recorded.value = value
            recordMeasurement(recorded)
        } else if case .definition(let definition) = selection {
            recordMeasurement(definition.measurementObservation(value: value))
        }
    }

    private func recordMeasurement(_ observation: MeasurementObservation) {
        if let index = content.measurements.firstIndex(where: { $0.id == observation.id }) {
            if content.measurements[index] != observation {
                content.measurements[index] = observation
            }
        } else {
            content.measurements.append(observation)
        }
    }

    private var detailsSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            DatePicker("Date and time", selection: $content.occurredAt)
                // Dates remain editable in the journal's original zone after travelling.
                .environment(\.timeZone, TimeZone(identifier: content.timeZoneIdentifier) ?? timeZone)
                .accessibilityIdentifier("composer.date")
            DisclosureGroup("Tags and options", isExpanded: $showsDetails) {
                TextField("Tags separated by commas", text: $tagsText).textFieldStyle(.roundedBorder)
                HStack {
                    TextField("Important day (optional)", text: Binding {
                        content.importantDay ?? ""
                    } set: { value in
                        content.importantDay = value.isEmpty ? nil : value
                    })
                    .textFieldStyle(.roundedBorder)
                    Menu("Suggested categories", systemImage: "calendar.badge.plus") {
                        ForEach(["Birthday", "Relationship", "Work", "Travel", "Anniversary", "Graduation", "Personal milestone"], id: \.self) { name in
                            Button(name) { content.importantDay = name }
                        }
                    }
                    .labelStyle(.iconOnly)
                }
                Toggle("Favourite", isOn: $content.isFavorite)
                Toggle("Pin entry", isOn: $content.isPinned)
            }
        }
    }

    private func removeButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(role: .destructive, action: action) {
            Image(systemName: "minus.circle")
                .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("Remove \(label)")
    }

    private func activeDefinitions(for kind: TrackingKind) -> [TrackingDefinition] {
        definitions.filter { $0.kind == kind && !$0.isArchived && !privacy.hides($0, unlocked: privateAccess.isUnlocked) }
    }

    private func setIntensity(_ intensity: Int?, for id: UUID) {
        if let index = content.emotions.firstIndex(where: { $0.id == id }) {
            content.emotions[index].intensity = intensity
        }
    }

    private static func tags(in value: String) -> [String] {
        var seen: Set<String> = []
        return value.split(separator: ",").compactMap {
            let tag = $0.trimmingCharacters(in: .whitespacesAndNewlines)
            return !tag.isEmpty && seen.insert(tag.lowercased()).inserted ? tag : nil
        }
    }

    private func loadDraftIfNeeded() {
        guard !request.isEditing, !triedDraftLoad else { return }
        triedDraftLoad = true
        do {
            pendingDraft = try FeltStore.loadDraft()
            if pendingDraft != nil {
                showsDraftPrompt = true
            } else {
                canWriteDraft = true
                storeDraft()
            }
        } catch {
            problem = "Felt couldn’t open your draft. You can still save a new entry."
        }
    }

    private func resumeDraft() {
        guard let pending = pendingDraft else { return }
        pendingDraft = nil
        do {
            // Re-read when claiming so a prompt left open in another window
            // cannot load an older copy of the draft after the owner closes.
            let draft = try FeltStore.claimDraft(entryID: pending.entryID, for: request.id)
            content = draft
            scrollRequest = "mood"
            tagsText = draft.tags.joined(separator: ", ")
            showsWriting = !draft.note.isEmpty || !draft.title.isEmpty || draft.attachments?.isEmpty == false
            showsMeasurements = !draft.measurements.isEmpty
            canWriteDraft = true
        } catch {
            problem = error.localizedDescription
        }
    }

    private func discardDraft() {
        guard let draft = pendingDraft else { return }
        pendingDraft = nil
        do {
            let latest = try FeltStore.claimDraft(entryID: draft.entryID, for: request.id)
            guard latest == draft else { throw FeltStoreError.draftChanged }
            try FeltStore.saveDraft(nil, entryID: draft.entryID, editorID: request.id)
            canWriteDraft = true
            storeDraft()
        } catch {
            FeltStore.releaseDraft(for: request.id)
            problem = (error as? FeltStoreError)?.errorDescription ?? "Felt couldn’t remove the draft. You can still save this entry."
        }
    }

    private func storeDraft() {
        guard canWriteDraft, !committed, !request.isEditing else { return }
        do {
            try FeltStore.saveDraft(content.hasContent ? content : nil, entryID: content.entryID, editorID: request.id)
            failedToSaveDraft = false
        } catch FeltStoreError.draftOccupied {
            canWriteDraft = false
            problem = "Another Felt window has a draft. Save this entry before closing it."
        } catch {
            if !failedToSaveDraft {
                problem = "Felt couldn’t preserve this draft. Save your entry before closing it."
                failedToSaveDraft = true
            }
        }
    }

    private func importPhoto(_ photo: PhotosPickerItem?) async {
        guard let photo else { return }
        // The composer owns this transfer so collapsing the writing section
        // cannot cancel it or allow Save while the selected photo is pending.
        defer { if !Task.isCancelled && selectedPhoto == photo { selectedPhoto = nil } }
        do {
            guard let data = try await photo.loadTransferable(type: Data.self) else {
                throw JournalAttachment.Failure.invalidImage
            }
            guard !Task.isCancelled, selectedPhoto == photo else { return }
            let attachment = try JournalAttachment.photo(data)
            content.attachments = try attachment.appended(to: content.attachments)
        } catch {
            if !Task.isCancelled && selectedPhoto == photo { problem = error.localizedDescription }
        }
    }

    private func save(asSeparateEntry: Bool = false) {
        guard canSave, !committed, !recording else { return }
        draftSaveConflict = false
        do {
            var updated = content
            updated.tags = Self.tags(in: tagsText)
            if asSeparateEntry {
                try FeltStore.saveConflictingDraftAsSeparateEntry(updated, in: context, privacy: privacy)
            } else {
                let original = request.isEditing ? request.content : nil
                try FeltStore.saveEntry(updated, replacing: original, in: context, privacy: privacy)
            }
            committed = true
        } catch FeltStoreError.entryChanged where !request.isEditing && !asSeparateEntry {
            draftSaveConflict = true
            problem = "An entry with this draft’s identity is already saved. You can keep editing or save this draft as a separate entry."
            return
        } catch {
            problem = (error as? LocalizedError)?.errorDescription ?? "Felt couldn’t save your entry. Your changes are still here."
            return
        }
        do {
            if canWriteDraft { try FeltStore.saveDraft(nil, entryID: content.entryID, editorID: request.id) }
            dismiss()
        } catch {
            problem = "Your entry is saved. Felt couldn’t remove its draft."
        }
    }
}
