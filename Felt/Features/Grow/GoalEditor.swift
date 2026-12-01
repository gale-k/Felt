import SwiftData
import SwiftUI

/// The sheet captures the initial rule so the user can cancel an entire edit.
struct GoalEditorRequest: Identifiable {
    let id = UUID()
    var habit: Habit?
    var rule: HabitLogRule?
    var suggestion: HabitSuggestion?
}

struct GoalEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var name: String
    @State private var source: Source
    @State private var selectedIDs: Set<UUID>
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
                            GoalLogItems(selection: $selectedIDs)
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
                try FeltStore.update(habit, name: name, logRule: rule, in: context)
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
    @Binding var selection: Set<UUID>
    @State private var search = ""

    var body: some View {
        // Retain old selections when a definition is archived. A missing or
        // private definition can still be removed without exposing its name.
        let visible = definitions.filter {
            !privacy.hides($0, unlocked: false) && (!$0.isArchived || selection.contains($0.id))
        }
        let unavailable = selection.subtracting(visible.map(\.id))
        let matches = visible.filter {
            search.isEmpty || $0.name.localizedStandardContains(search) || $0.group.localizedStandardContains(search)
        }
        List {
            if search.isEmpty && !unavailable.isEmpty {
                Section("Unavailable") {
                    ForEach(unavailable.sorted { $0.uuidString < $1.uuidString }, id: \.self) { id in
                        item("Unavailable log item", id: id)
                    }
                }
            }
            ForEach([TrackingKind.activity, .measurement, .emotion, .mood]) { kind in
                let options = matches.filter { $0.kind == kind }.sorted {
                    $0.name.localizedStandardCompare($1.name) == .orderedAscending
                }
                if !options.isEmpty {
                    Section(title(for: kind)) {
                        ForEach(options) { definition in
                            item(definition.name, id: definition.id,
                                 subtitle: definition.isArchived ? "Archived" : definition.group)
                        }
                    }
                }
            }
            if matches.isEmpty && (!search.isEmpty || unavailable.isEmpty) {
                ContentUnavailableView("No log items found", systemImage: "magnifyingglass")
            }
        }
        .navigationTitle("Log items")
        .searchable(text: $search, prompt: "Find a log item")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
                    .accessibilityIdentifier("grow.finishLogItems")
            }
        }
    }

    private func item(_ name: String, id: UUID, subtitle: String = "") -> some View {
        let selected = selection.contains(id)
        return Button {
            if selected { selection.remove(id) }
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
