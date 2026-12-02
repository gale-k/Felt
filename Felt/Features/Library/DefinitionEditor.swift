import SwiftData
import SwiftUI

struct DefinitionEditorRequest: Identifiable {
    let id = UUID()
    let content: DefinitionContent
    var definition: TrackingDefinition?
}

struct DefinitionEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var context
    @Environment(\.sensitivePolicy) private var privacy
    @Environment(PrivateJournalAccess.self) private var privateAccess
    @Query(sort: \TrackingGroup.sortOrder) private var groups: [TrackingGroup]
    let request: DefinitionEditorRequest
    private let onSaved: ((TrackingDefinition) -> Void)?
    @State private var content: DefinitionContent
    @State private var rangeMin = ""
    @State private var rangeMax = ""
    @State private var step = ""
    @State private var problem: String?

    init(request: DefinitionEditorRequest, onSaved: ((TrackingDefinition) -> Void)? = nil) {
        self.request = request
        self.onSaved = onSaved
        _content = State(initialValue: request.content)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $content.name)
                    if content.kind == .mood {
                        Picker("Mood category", selection: $content.category) {
                            ForEach(MoodCategory.allCases.reversed()) { category in
                                Text("\(category.name) (\(category.score))").tag(category)
                            }
                        }
                    }
                    if content.kind == .emotion || content.kind == .activity {
                        Picker("Group", selection: $content.group) {
                            Text("Ungrouped").tag("")
                            ForEach(groupOptions) { group in
                                Text(group.name).tag(group.name)
                            }
                        }
                    }
                }
                Section("Appearance") {
                    if TrackingKind.selectableKinds.contains(content.kind) {
                        TrackingIconField(icon: $content.icon, fallback: content.kind.selectionSymbol)
                    } else {
                        TextField("Icon", text: $content.icon, prompt: Text("SF Symbol name or emoji"))
                    }
                    TrackingColourField(colour: $content.colorHex, fallback: defaultColor)
                }
                if content.kind == .measurement {
                    measurementSection
                }
                Section {
                    Toggle("Favourite", isOn: $content.isFavorite)
                    if request.definition != nil {
                        Toggle("Archived", isOn: $content.isArchived)
                    }
                } footer: {
                    if request.definition != nil {
                        Text("Existing entries keep their recorded labels and values.")
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(request.definition == nil ? "Add \(content.kind.rawValue)" : "Edit \(content.kind.rawValue)")
            .onAppear {
                rangeMin = content.measurement.min?.formatted(format) ?? ""
                rangeMax = content.measurement.max?.formatted(format) ?? ""
                step = content.measurement.step.formatted(format)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(content.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("tracking.definition.save")
                }
            }
            .alert("Couldn’t save definition", isPresented: Binding(
                get: { problem != nil },
                set: { if !$0 { problem = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(problem ?? "")
            }
        }
        .modifier(PrivateScreenCover())
        .onChange(of: privateAccess.isUnlocked) { _, unlocked in
            if !unlocked, privacy.isSensitive(groupName: content.group)
                || request.definition.map({ privacy.hides($0, unlocked: false) }) == true { dismiss() }
        }
        #if os(macOS)
        .frame(minWidth: 440, minHeight: content.kind == .measurement ? 540 : 370)
        #endif
    }

    private var measurementSection: some View {
        Section("Numeric input") {
            TextField("Minimum", text: $rangeMin, prompt: Text("No minimum"))
            TextField("Maximum", text: $rangeMax, prompt: Text("No maximum"))
            TextField("Step", text: $step)
            TextField("Unit", text: $content.measurement.unit, prompt: Text("Optional unit"))
        }
    }

    private var format: FloatingPointFormatStyle<Double> {
        .number.locale(locale).grouping(.never).precision(.significantDigits(1...17))
    }

    private var groupOptions: [TrackingGroup] {
        // The existing group still appears while editing a member of an archived group.
        groups.filter {
            $0.kind == content.kind && (!$0.isArchived || $0.name == content.group)
                && (privateAccess.isUnlocked || !privacy.isSensitive(groupID: $0.id))
        }
    }

    private var defaultColor: String {
        if content.kind == .mood { return content.category.colorHex }
        return groupOptions.first { $0.name == content.group }?.colorHex ?? ""
    }

    private func save() {
        var updated = content
        updated.icon = content.icon.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.group = content.group.trimmingCharacters(in: .whitespacesAndNewlines)

        guard let colour = TrackingColourField.normalised(content.colorHex) else {
            problem = "Enter a six-digit colour such as #A18AB6, or leave the colour empty."
            return
        }
        updated.colorHex = colour

        if updated.kind == .measurement {
            guard let configuration = parseMeasurement() else { return }
            updated.measurement = configuration
        }

        do {
            // Let the calling composer refresh any pending observation only after the library save succeeds.
            let definition = try FeltStore.saveDefinition(updated, editing: request.definition, in: context)
            onSaved?(definition)
            dismiss()
        } catch {
            problem = (error as? FeltStoreError)?.errorDescription ?? "Your changes are still here."
        }
    }

    private func parseMeasurement() -> MeasurementConfiguration? {
        let minInput = rangeMin.trimmingCharacters(in: .whitespacesAndNewlines)
        let maxInput = rangeMax.trimmingCharacters(in: .whitespacesAndNewlines)
        let minValue = minInput.isEmpty ? nil : (try? Double(minInput, format: format))
        let maxValue = maxInput.isEmpty ? nil : (try? Double(maxInput, format: format))
        guard (minInput.isEmpty || minValue != nil), (maxInput.isEmpty || maxValue != nil),
              let stepValue = try? Double(step.trimmingCharacters(in: .whitespacesAndNewlines), format: format) else {
            problem = "Enter numbers for any bounds and the step. Leave an optional bound empty if it doesn’t apply."
            return nil
        }
        let configuration = MeasurementConfiguration(min: minValue, max: maxValue, step: stepValue, unit: content.measurement.unit)
        guard configuration.isValid else {
            problem = "Use a step greater than zero and a maximum larger than the minimum."
            return nil
        }
        return configuration
    }
}
