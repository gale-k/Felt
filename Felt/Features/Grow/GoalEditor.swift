import SwiftData
import SwiftUI

/// The sheet captures the initial rule so the user can cancel an entire edit.
struct GoalEditorRequest: Identifiable {
    let id = UUID()
    var habit: Habit?
    var rule: HabitLogRule?
    var continuations: [HabitLogReplacement] = []
    var suggestion: HabitSuggestion?
}

struct GoalEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var name: String
    @State private var source: Source
    @State private var selectedIDs: Set<UUID>
    @State private var replacements: [UUID: UUID] = [:]
    @State private var untickIfLogged = false
    @State private var failure: String?
    let request: GoalEditorRequest

    private enum Source: String, CaseIterable, Identifiable {
        case manual = "Check off manually"
        case items = "Selected log items"
        case journal = "Any journal entry"

        var id: Self { self }
    }

    init(request: GoalEditorRequest) {
        self.request = request
        _name = State(initialValue: request.habit?.name ?? request.suggestion?.name ?? "")
        switch request.rule {
        case .observations(let ids):
            _source = State(initialValue: .items)
            _selectedIDs = State(initialValue: Set(ids))
        case .untickWhenLogged(let ids):
            _source = State(initialValue: .items)
            _selectedIDs = State(initialValue: Set(ids))
            _untickIfLogged = State(initialValue: true)
        case .anyEntry:
            _source = State(initialValue: .journal)
            _selectedIDs = State(initialValue: [])
        case nil:
            _source = State(initialValue: .manual)
            _selectedIDs = State(initialValue: [])
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Goal name", text: $name)
                    .accessibilityIdentifier("grow.goalName")
                Section {
                    Picker("Completion", selection: $source) {
                        ForEach(Source.allCases) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                    .pickerStyle(.menu)
                    .accessibilityIdentifier("grow.goalSource")
                    if source == .items {
                        NavigationLink {
                            GoalLogItems(selection: $selectedIDs, replacements: $replacements,
                                         continuations: request.continuations)
                        } label: {
                            LabeledContent("Choose log items", value: "\(selectedIDs.count) selected")
                        }
                        .accessibilityIdentifier("grow.chooseLogItems")
                        // Only selected log items can cancel a manual check-off.
                        Toggle("Untick if logged", isOn: $untickIfLogged)
                            .accessibilityIdentifier("grow.untickIfLogged")
                    }
                } footer: {
                    if source == .items && untickIfLogged {
                        Text("Check off this goal yourself. Saving a matching log entry clears that day’s checkmark. Private entries are excluded.")
                    } else if source != .manual {
                        Text("Matching entries from the day this goal started count once per day. You can still check it off yourself. Private entries are excluded.")
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(request.habit == nil ? "New daily goal" : "Edit daily goal")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                                  (source == .items && selectedIDs.isEmpty))
                        .accessibilityIdentifier("grow.saveGoal")
                }
            }
            .alert("Felt couldn’t save the goal", isPresented: Binding(
                get: { failure != nil }, set: { if !$0 { failure = nil } }
            )) {
                Button("OK", role: .cancel) { failure = nil }
            } message: {
                Text(failure ?? "")
            }
        }
        .tint(FeltTheme.grow)
    }

    private func save() {
        let ids = Array(selectedIDs)
        let rule: HabitLogRule? = switch source {
        case .manual: nil
        case .journal: .anyEntry
        case .items: untickIfLogged ? .untickWhenLogged(ids) : .observations(ids)
        }
        do {
            if let habit = request.habit {
                let now = Date.now
                let additions = replacements.map { source, target in
                    HabitLogReplacement(selectedID: source, replacementID: target, startsAt: now)
                }
                try FeltStore.update(habit, name: name, logRule: rule, continuations: additions, in: context)
            } else {
                let habit = Habit(name: name, symbol: request.suggestion?.symbol ?? "leaf")
                try FeltStore.insert(habit, logRule: rule, in: context)
            }
            dismiss()
        } catch {
            failure = error.localizedDescription
        }
    }
}

private struct GoalLogItems: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.sensitivePolicy) private var privacy
    @Query private var definitions: [TrackingDefinition]
    @Query private var groups: [TrackingGroup]
    @Query private var memberships: [ActivityGroupMembership]
    @Query private var exclusions: [ActivityGroupExclusion]
    @Binding var selection: Set<UUID>
    @Binding var replacements: [UUID: UUID]
    let continuations: [HabitLogReplacement]
    var replacing: UUID? = nil
    @State private var search = ""
    @State private var requestedReplacement: UUID?

    var body: some View {
        let visible = TrackingSelection.goalItems(definitions: definitions, groups: groups, memberships: memberships,
                                                  exclusions: exclusions, privacy: privacy)
        let visibleByID = Dictionary(visible.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let unavailable = selection.subtracting(visibleByID.keys)
        let matches = visible.filter {
            search.isEmpty || $0.name.localizedStandardContains(search) || $0.group.localizedStandardContains(search)
        }
        List {
            if replacing == nil && search.isEmpty && !unavailable.isEmpty {
                Section {
                    ForEach(unavailable.sorted { $0.uuidString < $1.uuidString }, id: \.self) { id in
                        unavailableItem(id, visibleByID: visibleByID)
                    }
                } header: {
                    Text("Earlier log items")
                } footer: {
                    Text("Choose a replacement to link future logs while keeping the goal’s history.")
                }
            }
            ForEach([TrackingKind.activity, .measurement, .emotion, .mood]) { kind in
                let options = matches.filter { $0.kind == kind }.sorted {
                    $0.name.localizedStandardCompare($1.name) == .orderedAscending
                }
                if !options.isEmpty {
                    Section(title(for: kind)) {
                        ForEach(options) { definition in
                            item(definition.name, id: definition.id, subtitle: definition.group)
                        }
                    }
                }
            }
            if matches.isEmpty && (replacing != nil || !search.isEmpty || unavailable.isEmpty) {
                ContentUnavailableView("No log items found", systemImage: "magnifyingglass")
            }
        }
        .navigationTitle(replacing == nil ? "Log items" : "Choose replacement")
        .searchable(text: $search, prompt: "Find a log item")
        .navigationDestination(item: $requestedReplacement) { id in
            GoalLogItems(selection: $selection, replacements: $replacements, continuations: continuations, replacing: id)
        }
        .toolbar {
            if replacing == nil {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .accessibilityIdentifier("grow.finishLogItems")
                }
            }
        }
    }

    private func unavailableItem(_ id: UUID, visibleByID: [UUID: TrackingDefinition]) -> some View {
        // Keep the historical selection in the rule and display only public current definitions.
        let latest = continuations.filter { $0.selectedID == id && visibleByID[$0.replacementID] != nil }
            .max { $0.startsAt < $1.startsAt }?.replacementID
        let replacement = (replacements[id] ?? latest).flatMap { visibleByID[$0] }
        let earlier = definitions.first { $0.id == id && !privacy.hides($0, unlocked: false) }
        return Menu {
            if latest == nil {
                Button("Choose replacement", systemImage: "arrow.left.arrow.right") { requestedReplacement = id }
            }
            Button("Remove from goal", systemImage: "minus.circle", role: .destructive) {
                selection.remove(id)
                replacements[id] = nil
            }
        } label: {
            LabeledContent(earlier?.name ?? (replacement == nil ? "Unavailable log item" : "Earlier log item"),
                           value: replacement.map { "Continues with \($0.name)" } ?? "Choose replacement")
        }
        .accessibilityIdentifier("grow.unavailableLogItem.\(id.uuidString)")
    }

    private func item(_ name: String, id: UUID, subtitle: String = "") -> some View {
        let selected = replacing.map { replacements[$0] == id } ?? selection.contains(id)
        return Button {
            if let replacing {
                replacements[replacing] = id
                dismiss()
            } else if selected { selection.remove(id) }
            else { selection.insert(id) }
        } label: {
            HStack {
                VStack(alignment: .leading) {
                    Text(name).foregroundStyle(FeltTheme.ink)
                    if !subtitle.isEmpty {
                        Text(subtitle).font(.caption).foregroundStyle(FeltTheme.mutedInk)
                    }
                }
                Spacer()
                if selected { Image(systemName: "checkmark").accessibilityHidden(true) }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("grow.logItem.\(id.uuidString)")
    }

    private func title(for kind: TrackingKind) -> String {
        switch kind {
        case .activity: "Activities"
        case .measurement: "Measurements"
        case .emotion: "Emotions"
        case .mood: "Moods"
        }
    }
}
