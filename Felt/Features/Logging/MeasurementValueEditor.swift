import SwiftUI

enum MeasurementSelection: Identifiable {
    case definition(TrackingDefinition)
    case recorded(MeasurementObservation)

    var id: UUID {
        switch self {
        case .definition(let definition): definition.id
        case .recorded(let observation): observation.id
        }
    }

    var name: String {
        switch self {
        case .definition(let definition): definition.name
        case .recorded(let observation): observation.name
        }
    }

    var configuration: MeasurementConfiguration {
        switch self {
        case .definition(let definition): definition.measurement
        case .recorded(let observation): observation.configuration
        }
    }
}

struct MeasurementValueEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    let selection: MeasurementSelection
    let onSave: (MeasurementObservation) -> Void
    @State private var input = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Value", text: $input)
                        #if os(iOS)
                        .keyboardType(configuration.min.map { $0 >= 0 } == true ? .decimalPad : .numbersAndPunctuation)
                        #endif
                        .accessibilityIdentifier("composer.measurement.value")
                    Stepper("Adjust by \(configuration.step.formatted(format))") {
                        adjust(up: true)
                    } onDecrement: {
                        adjust(up: false)
                    }

                    if configuration.isValid, let minimum = configuration.min, let maximum = configuration.max,
                       configuration.step <= maximum - minimum {
                        Slider(
                            value: Binding(get: { value.map { min(maximum, max(minimum, $0)) } ?? minimum },
                                           set: { input = $0.formatted(format) }),
                            in: minimum...maximum,
                            step: configuration.step
                        ) {
                            Text(selection.name)
                        } minimumValueLabel: {
                            Text(minimum.formatted(format))
                        } maximumValueLabel: {
                            Text(maximum.formatted(format))
                        }
                    }
                } header: {
                    if !configuration.unit.isEmpty { Text(configuration.unit) }
                } footer: {
                    if let rangeDescription { Text(rangeDescription) }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(selection.name)
            .onAppear {
                if case .recorded(let observation) = selection, input.isEmpty {
                    input = observation.value.formatted(format)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", action: save)
                        .disabled(validValue == nil)
                        .accessibilityIdentifier("composer.measurement.done")
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 400, minHeight: 290)
        #endif
    }

    private var configuration: MeasurementConfiguration { selection.configuration }
    private var format: FloatingPointFormatStyle<Double> {
        .number.locale(locale).grouping(.never).precision(.significantDigits(1...17))
    }

    private var value: Double? {
        guard let value = try? Double(input.trimmingCharacters(in: .whitespacesAndNewlines), format: format),
              value.isFinite else { return nil }
        return value
    }

    private var validValue: Double? {
        guard let value, configuration.contains(value) else { return nil }
        return value
    }

    private var rangeDescription: String? {
        switch (configuration.min, configuration.max) {
        case (let minimum?, let maximum?):
            "Enter a value from \(minimum.formatted(format)) to \(maximum.formatted(format))."
        case (let minimum?, nil): "Minimum \(minimum.formatted(format))"
        case (nil, let maximum?): "Maximum \(maximum.formatted(format))"
        case (nil, nil): nil
        }
    }

    private func adjust(up: Bool) {
        let current = value ?? configuration.min ?? configuration.max ?? 0
        let updated = current + (up ? configuration.step : -configuration.step)
        guard updated.isFinite else { return }
        let bounded = min(configuration.max ?? updated, max(configuration.min ?? updated, updated))
        input = bounded.formatted(format)
    }

    private func save() {
        guard let validValue else { return }
        switch selection {
        case .definition(let definition):
            onSave(definition.measurementObservation(value: validValue))
        case .recorded(var observation):
            // Correcting a value retains the configuration that was saved at the time of logging.
            observation.value = validValue
            onSave(observation)
        }
        dismiss()
    }
}
