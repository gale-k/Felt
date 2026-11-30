import SwiftData
import SwiftUI

enum EntryIntent {
    case mood, note, activity, measurement

    fileprivate static func forContent(_ content: EntryContent) -> Self {
        if content.mood != nil { return .mood }
        if !content.title.isEmpty || !content.note.isEmpty { return .note }
        return content.activities.isEmpty ? .measurement : .activity
    }
}

struct EntryComposerRequest: Identifiable {
    let id = UUID()
    fileprivate let intent: EntryIntent
    fileprivate let content: EntryContent
    fileprivate let existingEntry: JournalEntry?

    static func new(intent: EntryIntent = .mood, date: Date = .now, mood: MoodSnapshot? = nil) -> Self {
        var content = EntryContent()
        content.occurredAt = date
        content.mood = mood
        return Self(intent: intent, content: content, existingEntry: nil)
    }

    static func edit(entry: JournalEntry) -> Self {
        let content = entry.content
        return Self(intent: .forContent(content), content: content, existingEntry: entry)
    }

    static func duplicate(entry: JournalEntry) -> Self {
        var content = entry.content
        content.entryID = UUID()
        return Self(intent: .forContent(content), content: content, existingEntry: nil)
    }
}

struct EntryComposer: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicType
    @Environment(\.modelContext) private var context
    @Environment(\.timeZone) private var timeZone
    @Query(sort: \TrackingDefinition.sortOrder) private var definitions: [TrackingDefinition]

    private let request: EntryComposerRequest
    @State private var intent: EntryIntent
    @State private var content: EntryContent
    @State private var tagsText: String
    @State private var showsWriting: Bool
    @State private var showsObservations: Bool
    @State private var showsDetails = false
    @State private var showsMoreMoods = false
    @State private var measurement: MeasurementSelection?
    @State private var pendingDraft: EntryContent?
    @State private var showsDraftPrompt = false
    @State private var canWriteDraft = false
    @State private var triedDraftLoad = false
    @State private var committed = false
    @State private var failedToSaveDraft = false
    @State private var problem: String?

    init(request: EntryComposerRequest) {
        self.request = request
        _intent = State(initialValue: request.intent)
        _content = State(initialValue: request.content)
        _tagsText = State(initialValue: request.content.tags.joined(separator: ", "))
        _showsWriting = State(initialValue: request.intent == .note || !request.content.note.isEmpty || !request.content.title.isEmpty)
        _showsObservations = State(initialValue: request.intent == .activity || request.intent == .measurement ||
            !request.content.emotions.isEmpty || !request.content.activities.isEmpty || !request.content.measurements.isEmpty)
    }

    var body: some View {
        NavigationStack {
            Form {
                if intent == .mood {
                    moodSection
                }
                if intent == .activity || intent == .measurement || intent == .mood {
                    observationsSection
                }
                writingSection
                if intent == .note {
                    observationsSection
                }
                if intent != .mood {
                    moodSection
                }
                detailsSection
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .background(FeltTheme.canvas)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(request.existingEntry == nil ? "log" : "edit entry.")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                        .accessibilityIdentifier("composer.close")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .buttonStyle(.borderedProminent)
                        .disabled(!canSave || committed)
                        .accessibilityIdentifier("composer.save")
                }
            }
            .tint(FeltTheme.identity)
            .sheet(item: $measurement) { selection in
                MeasurementValueEditor(selection: selection) { observation in
                    if let index = content.measurements.firstIndex(where: { $0.id == observation.id }) {
                        content.measurements[index] = observation
                    } else {
                        content.measurements.append(observation)
                    }
                }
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
                Button("OK", role: .cancel) {
                    if committed { dismiss() }
                }
            } message: {
                Text(problem ?? "")
            }
            .task { loadDraftIfNeeded() }
            .onChange(of: content) { _, _ in storeDraft() }
            .onChange(of: tagsText) { _, value in content.tags = Self.tags(in: value) }
        }
        #if os(macOS)
        .frame(minWidth: 550, minHeight: 590)
        #endif
    }

    private var canSave: Bool {
        guard pendingDraft == nil else { return false }
        switch intent {
        case .mood:
            // Existing entries can retain standalone information when their mood is removed.
            return content.mood != nil || (request.existingEntry != nil && content.hasContent)
        case .note, .activity, .measurement:
            return content.hasContent
        }
    }

    private var moodSection: some View {
        Section {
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
            if intent == .mood && content.mood == nil && request.existingEntry == nil {
                Button("Log without a mood") {
                    intent = .note
                    showsWriting = true
                }
                .buttonStyle(.borderless)
            }
        } header: {
            Text(intent == .mood ? "How are you feeling?" : "Mood · Optional")
                .textCase(nil)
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
        Section {
            DisclosureGroup("Writing", isExpanded: $showsWriting) {
                TextField("Title", text: $content.title)
                    .accessibilityIdentifier("composer.title")
                TextField("Write a note…", text: $content.note, axis: .vertical)
                    .lineLimit(4...12)
                    .accessibilityIdentifier("composer.note")
            }
        }
    }

    private var observationsSection: some View {
        Section {
            DisclosureGroup("Emotions, activities and measurements", isExpanded: $showsObservations) {
                NavigationLink {
                    DefinitionPicker(
                        title: "Emotions",
                        definitions: activeDefinitions(for: .emotion),
                        selectedIDs: Set(content.emotions.map(\.id)),
                        onSelect: toggleEmotion
                    )
                } label: {
                    Label("Emotions", systemImage: "heart")
                }
                ForEach(content.emotions, id: \.id) { observation in
                    HStack {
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
                        Spacer()
                        removeButton(observation.name) { content.emotions.removeAll { $0.id == observation.id } }
                    }
                }

                NavigationLink {
                    DefinitionPicker(
                        title: "Activities",
                        definitions: activeDefinitions(for: .activity),
                        selectedIDs: Set(content.activities.map(\.id)),
                        onSelect: toggleActivity
                    )
                } label: {
                    Label("Activities", systemImage: "circle.grid.2x2")
                }
                ForEach($content.activities) { $observation in
                    VStack(alignment: .leading, spacing: 0) {
                        HStack {
                            Text(observation.name)
                            Spacer()
                            removeButton(observation.name) {
                                let id = observation.id
                                content.activities.removeAll { $0.id == id }
                            }
                        }
                        TextField("Activity note", text: $observation.note)
                            .font(.subheadline)
                            .accessibilityLabel("Note for \(observation.name)")
                    }
                }

                Menu {
                    ForEach(activeDefinitions(for: .measurement).filter { definition in
                        !content.measurements.contains { $0.id == definition.id }
                    }) { definition in
                        Button(definition.name) { measurement = .definition(definition) }
                    }
                } label: {
                    Label("Add measurement", systemImage: "ruler")
                }
                .disabled(activeDefinitions(for: .measurement).allSatisfy { definition in
                    content.measurements.contains { $0.id == definition.id }
                })
                ForEach(content.measurements, id: \.id) { observation in
                    HStack {
                        Button {
                            measurement = .recorded(observation)
                        } label: {
                            Text("\(observation.name) · \(observation.formattedValue)")
                        }
                        .buttonStyle(.borderless)
                        Spacer()
                        removeButton(observation.name) { content.measurements.removeAll { $0.id == observation.id } }
                    }
                }
            }
        }
    }

    private var detailsSection: some View {
        Section {
            DatePicker("Date and time", selection: $content.occurredAt)
                // Dates remain editable in the journal's original zone after travelling.
                .environment(\.timeZone, TimeZone(identifier: content.timeZoneIdentifier) ?? timeZone)
                .accessibilityIdentifier("composer.date")
            DisclosureGroup("Tags and options", isExpanded: $showsDetails) {
                TextField("Tags separated by commas", text: $tagsText)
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
        definitions.filter { $0.kind == kind && !$0.isArchived }
    }

    private func toggleEmotion(_ definition: TrackingDefinition) {
        if let index = content.emotions.firstIndex(where: { $0.id == definition.id }) {
            content.emotions.remove(at: index)
        } else {
            content.emotions.append(definition.emotionObservation())
        }
    }

    private func toggleActivity(_ definition: TrackingDefinition) {
        if let index = content.activities.firstIndex(where: { $0.id == definition.id }) {
            content.activities.remove(at: index)
        } else {
            content.activities.append(definition.activityObservation())
        }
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
        guard request.existingEntry == nil, !triedDraftLoad else { return }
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
        guard let draft = pendingDraft else { return }
        pendingDraft = nil
        content = draft
        intent = .forContent(draft)
        tagsText = draft.tags.joined(separator: ", ")
        showsWriting = !draft.note.isEmpty || !draft.title.isEmpty
        showsObservations = !draft.emotions.isEmpty || !draft.activities.isEmpty || !draft.measurements.isEmpty
        canWriteDraft = true
    }

    private func discardDraft() {
        guard let draft = pendingDraft else { return }
        pendingDraft = nil
        do {
            try FeltStore.saveDraft(nil, ownedBy: draft.entryID)
            canWriteDraft = true
            storeDraft()
        } catch {
            problem = "Felt couldn’t remove the draft. You can still save this entry."
        }
    }

    private func storeDraft() {
        guard canWriteDraft, !committed, request.existingEntry == nil else { return }
        do {
            try FeltStore.saveDraft(content.hasContent ? content : nil, ownedBy: content.entryID)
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

    private func save() {
        do {
            var updated = content
            updated.tags = Self.tags(in: tagsText)
            _ = try FeltStore.saveEntry(updated, editing: request.existingEntry, in: context)
            committed = true
        } catch {
            problem = (error as? FeltStoreError)?.errorDescription ?? "Felt couldn’t save your entry. Your changes are still here."
            return
        }
        do {
            // A recovered draft carries its original entry ID, so this retry can never create a second entry.
            if canWriteDraft { try FeltStore.saveDraft(nil, ownedBy: content.entryID) }
            dismiss()
        } catch {
            problem = "Your entry is saved. Felt couldn’t remove its draft."
        }
    }
}
