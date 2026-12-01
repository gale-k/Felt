import Foundation
import SwiftData

/// Library kinds share presentation settings while measurement and mood rules stay explicit.
enum TrackingKind: String, Codable, CaseIterable, Identifiable {
    case mood, emotion, activity, measurement

    var id: String { rawValue }
}

enum MoodCategory: Int, Codable, CaseIterable, Identifiable {
    case awful = 1
    case bad
    case meh
    case good
    case rad

    var id: Int { rawValue }
    var score: Int { rawValue }

    var name: String {
        switch self {
        case .rad: "Rad"
        case .good: "Good"
        case .meh: "Meh"
        case .bad: "Bad"
        case .awful: "Awful"
        }
    }

    var colorHex: String {
        switch self {
        case .rad: "#83AD91"
        case .good: "#ADC493"
        case .meh: "#DCC58A"
        case .bad: "#D5A28A"
        case .awful: "#BE899B"
        }
    }

    var emoji: String {
        switch self {
        case .rad: "😄"
        case .good: "🙂"
        case .meh: "😐"
        case .bad: "🙁"
        case .awful: "😞"
        }
    }
}

/// The version in force when a value is recorded is copied into its observation.
struct MeasurementConfiguration: Codable, Hashable {
    var min: Double?
    var max: Double?
    var step: Double = 1
    var unit = ""

    var isValid: Bool {
        guard step.isFinite, step > 0,
              min?.isFinite ?? true, max?.isFinite ?? true else { return false }
        if let min, let max { return min < max }
        return true
    }

    func contains(_ value: Double) -> Bool {
        guard value.isFinite else { return false }
        if let min, value < min { return false }
        if let max, value > max { return false }
        return true
    }

    // An omitted limit leaves that side open without bypassing the other bound.
    func clamped(_ value: Double) -> Double {
        let lowerBounded = Swift.max(min ?? -.infinity, value)
        return Swift.min(max ?? .infinity, lowerBounded)
    }
}

/// Forms work on a copy so abandoned edits never change a persistent definition.
struct DefinitionContent: Codable, Equatable {
    var kind: TrackingKind
    var name = ""
    var icon = ""
    var colorHex = ""
    var sortOrder = 0
    var isArchived = false
    var isFavorite = false
    var category: MoodCategory = .meh
    var group = ""
    var measurement = MeasurementConfiguration()
}

@Model
final class TrackingDefinition {
    private(set) var id: UUID = UUID()
    private var kindValue: String = TrackingKind.mood.rawValue
    private(set) var name = ""
    private(set) var icon = ""
    private(set) var colorHex = ""
    private(set) var sortOrder = 0
    private(set) var isArchived = false
    private(set) var isFavorite = false
    private var categoryValue: Int = MoodCategory.meh.rawValue
    private(set) var group = ""
    private var measurementMin: Double?
    private var measurementMax: Double?
    private var measurementStep: Double = 1
    private var measurementUnit = ""
    private(set) var createdAt: Date = Date.now
    private(set) var modifiedAt: Date = Date.now

    var kind: TrackingKind { TrackingKind(rawValue: kindValue) ?? .mood }
    var category: MoodCategory { MoodCategory(rawValue: categoryValue) ?? .meh }
    var measurement: MeasurementConfiguration {
        MeasurementConfiguration(min: measurementMin, max: measurementMax, step: measurementStep, unit: measurementUnit)
    }

    var content: DefinitionContent {
        DefinitionContent(
            kind: kind, name: name, icon: icon, colorHex: colorHex, sortOrder: sortOrder,
            isArchived: isArchived, isFavorite: isFavorite, category: category, group: group,
            measurement: measurement
        )
    }

    init(id: UUID = UUID(), content: DefinitionContent) {
        self.id = id
        kindValue = content.kind.rawValue
        apply(content)
    }

    func apply(_ content: DefinitionContent) {
        name = content.name
        icon = content.icon
        colorHex = content.colorHex
        sortOrder = content.sortOrder
        isArchived = content.isArchived
        isFavorite = content.isFavorite
        categoryValue = content.category.rawValue
        group = content.group
        measurementMin = content.measurement.min
        measurementMax = content.measurement.max
        measurementStep = content.measurement.step
        measurementUnit = content.measurement.unit
        modifiedAt = .now
    }

    func moodSnapshot() -> MoodSnapshot {
        MoodSnapshot(
            id: id, name: name, icon: icon, colorHex: colorHex.isEmpty ? category.colorHex : colorHex,
            score: category.score
        )
    }

    // Capture the effective colour, including an inherited group tint, at logging time.
    func emotionObservation(intensity: Int? = nil, resolvedColor: String? = nil) -> EmotionObservation {
        EmotionObservation(id: id, name: name, icon: icon, colorHex: resolvedColor ?? colorHex, intensity: intensity)
    }

    func activityObservation(note: String = "", resolvedColor: String? = nil) -> ActivityObservation {
        ActivityObservation(id: id, name: name, icon: icon, colorHex: resolvedColor ?? colorHex, group: group, note: note)
    }

    func measurementObservation(value: Double) -> MeasurementObservation {
        MeasurementObservation(id: id, name: name, icon: icon, colorHex: colorHex, value: value, configuration: measurement)
    }
}
