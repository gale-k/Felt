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
    let request: DefinitionEditorRequest
    @State private var content: DefinitionContent
    @State private var rangeMin = ""
    @State private var rangeMax = ""
    @State private var step = ""
    @State private var problem: String?

    init(request: DefinitionEditorRequest) {
        self.request = request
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
                        TextField("Group", text: $content.group, prompt: Text("Optional group"))
                    }
                }
                Section("Appearance") {
                    TextField("Icon", text: $content.icon, prompt: Text("SF Symbol name or emoji"))
                    HStack {
                        TextField("Colour", text: $content.colorHex, prompt: Text("Hex, e.g. #A18AB6"))
                        Circle()
                            .fill(FeltTheme.color(colorPreview))
                            .frame(width: 22, height: 22)
                            .accessibilityHidden(true)
                    }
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

    private var colorPreview: String {
        if content.kind == .mood && content.colorHex.isEmpty { return content.category.colorHex }
        return content.colorHex
    }

    private func save() {
        var updated = content
        updated.icon = content.icon.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.group = content.group.trimmingCharacters(in: .whitespacesAndNewlines)

        let colour = content.colorHex.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = colour.starts(with: "#") ? String(colour.dropFirst()) : colour
        guard colour.isEmpty || (digits.count == 6 && UInt32(digits, radix: 16) != nil) else {
            problem = "Enter a six-digit colour such as #A18AB6, or leave the colour empty."
            return
        }
        updated.colorHex = colour.isEmpty ? "" : "#" + digits.uppercased()

        if updated.kind == .measurement {
            guard let configuration = parseMeasurement() else { return }
            updated.measurement = configuration
        }

        do {
            try FeltStore.saveDefinition(updated, editing: request.definition, in: context)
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
