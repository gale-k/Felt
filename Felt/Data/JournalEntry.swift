import Foundation
import SwiftData

// Observations keep the definition UUID for grouping and the recorded label, icon
// and value rules for display. Editing the library does not revise past entries.
struct MoodSnapshot: Codable, Equatable, Identifiable {
    let id: UUID
    let name: String
    let icon: String
    let colorHex: String
    let score: Int

    var category: MoodCategory? { MoodCategory(rawValue: score) }
}

struct EmotionObservation: Codable, Equatable, Identifiable {
    let id: UUID
    let name: String
    let icon: String
    let colorHex: String
    var intensity: Int?
}

struct ActivityObservation: Codable, Equatable, Identifiable {
    let id: UUID
    let name: String
    let icon: String
    let colorHex: String
    let group: String
    var note: String
}

struct MeasurementObservation: Codable, Equatable, Identifiable {
    let id: UUID
    let name: String
    let icon: String
    let colorHex: String
    var value: Double
    let configuration: MeasurementConfiguration

    var unit: String { configuration.unit }

    var formattedValue: String {
        let number = value.formatted(.number.precision(.fractionLength(0...8)))
        return unit.isEmpty ? number : "\(number) \(unit)"
    }
}

/// A value copy supports validation, file-backed drafts, and explicit commits.
struct EntryContent: Codable, Equatable {
    var entryID: UUID = UUID()
    var occurredAt: Date = .now
    var timeZoneIdentifier = TimeZone.current.identifier
    var title = ""
    var note = ""
    var isFavorite = false
    var isPinned = false
    var tags: [String] = []
    var mood: MoodSnapshot?
    var emotions: [EmotionObservation] = []
    var activities: [ActivityObservation] = []
    var measurements: [MeasurementObservation] = []

    // Optional keys decode journal snapshots and drafts written by earlier releases.
    var attachments: [JournalAttachment]?
    var importantDay: String?
    var isPrivate: Bool?

    var hasContent: Bool {
        mood != nil || !emotions.isEmpty || !activities.isEmpty || !measurements.isEmpty
        || !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        || !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        || attachments?.isEmpty == false
    }
}

/// The journal lists need attachment names and counts, with no media payloads.
struct EntryPreview {
    let content: EntryContent
    let isReadable: Bool
}

@Model
final class JournalEntry {
    private(set) var id: UUID = UUID()
    private(set) var occurredAt: Date = Date.now
    // Keep the logging zone for future calendar options and faithful exports.
    private(set) var timeZoneIdentifier = "UTC"
    private(set) var title = ""
    private(set) var note = ""
    private(set) var isFavorite = false
    private(set) var isPinned = false
    private(set) var createdAt: Date = Date.now
    private(set) var modifiedAt: Date = Date.now

    /// Query fields remain indexed by SwiftData's store where appropriate. A
    /// versioned value payload keeps the observation snapshot atomic per entry.
    private var historyData: Data?

    var tags: [String] { history?.tags ?? [] }
    var mood: MoodSnapshot? { history?.mood }
    var emotions: [EmotionObservation] { history?.emotions ?? [] }
    var activities: [ActivityObservation] { history?.activities ?? [] }
    var measurements: [MeasurementObservation] { history?.measurements ?? [] }
    var historyIsReadable: Bool { historyData == nil || history != nil }

    var content: EntryContent { content(using: history) }

    // Backup and sync need the real media and can validate it in the same decode.
    var fullSnapshot: (content: EntryContent, isReadable: Bool) {
        let snapshot = history
        return (content(using: snapshot), historyData == nil || snapshot != nil)
    }

    var preview: EntryPreview {
        let data = historyData
        let snapshot = data.flatMap { Self.decodeHistory($0, includingMedia: false) }
        return EntryPreview(content: content(using: snapshot), isReadable: data == nil || snapshot != nil)
    }

    private func content(using snapshot: EntryHistory?) -> EntryContent {
        EntryContent(
            entryID: id, occurredAt: occurredAt, timeZoneIdentifier: timeZoneIdentifier,
            title: title, note: note, isFavorite: isFavorite,
            isPinned: isPinned, tags: snapshot?.tags ?? [], mood: snapshot?.mood,
            emotions: snapshot?.emotions ?? [], activities: snapshot?.activities ?? [],
            measurements: snapshot?.measurements ?? [], attachments: snapshot?.attachments, importantDay: snapshot?.importantDay,
            isPrivate: snapshot?.isPrivate
        )
    }

    init(id: UUID = UUID()) {
        self.id = id
    }

    /// A restore uses the original audit dates instead of treating old entries as new edits.
    convenience init(restoring content: EntryContent, createdAt: Date, modifiedAt: Date) throws {
        self.init(id: content.entryID)
        try applyRestored(content, createdAt: createdAt, modifiedAt: modifiedAt)
    }

    /// Keep the original edit timestamp when applying a version from another device.
    func applyRestored(_ content: EntryContent, createdAt: Date, modifiedAt: Date) throws {
        try apply(content)
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
    }

    func apply(_ content: EntryContent) throws {
        let snapshot = EntryHistory(
            tags: content.tags, mood: content.mood, emotions: content.emotions,
            activities: content.activities, measurements: content.measurements,
            attachments: content.attachments, importantDay: content.importantDay, isPrivate: content.isPrivate
        )
        historyData = try JSONEncoder().encode(snapshot)
        occurredAt = content.occurredAt
        timeZoneIdentifier = content.timeZoneIdentifier
        title = content.title
        note = content.note
        isFavorite = content.isFavorite
        isPinned = content.isPinned
        modifiedAt = .now
    }

    /// Mark historical snapshots without rewriting the entry's dates or observations.
    func sealAsPrivate() throws {
        guard var snapshot = history, snapshot.isPrivate != true else { return }
        snapshot.isPrivate = true
        historyData = try JSONEncoder().encode(snapshot)
    }

    private var history: EntryHistory? {
        historyData.flatMap { Self.decodeHistory($0, includingMedia: true) }
    }

    private static func decodeHistory(_ data: Data, includingMedia: Bool) -> EntryHistory? {
        let decoder = JSONDecoder()
        if !includingMedia {
            decoder.dataDecodingStrategy = .custom { decoder in
                let container = try decoder.singleValueContainer()
                let encoded = try container.decode(String.self)
                // Keep unreadable histories filtered. Validate the encoding
                // without allocating a decoded buffer for the attachment.
                let count = encoded.utf8.count
                let prefix = encoded.withCString { strspn($0, "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/") }
                let padding = count - prefix
                guard count.isMultiple(of: 4), padding <= 2,
                      encoded.utf8.suffix(padding).allSatisfy({ $0 == 61 }) else {
                    throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid attachment encoding")
                }
                return Data()
            }
        }
        guard let decoded = try? decoder.decode(EntryHistory.self, from: data), decoded.version == 1 else { return nil }
        return decoded
    }
}

private struct EntryHistory: Codable {
    var version = 1
    var tags: [String]
    var mood: MoodSnapshot?
    var emotions: [EmotionObservation]
    var activities: [ActivityObservation]
    var measurements: [MeasurementObservation]
    var attachments: [JournalAttachment]?
    var importantDay: String?
    var isPrivate: Bool?
}
