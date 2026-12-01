import SwiftUI
import UniformTypeIdentifiers

/// The file carries only the projected public entries prepared before export.
struct JournalCSVDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.commaSeparatedText] }
    let text: String

    init(entries: [EntryContent]) {
        let header = ["Date", "Title", "Note", "Mood", "Emotions", "Activities", "Measurements", "Tags"]
        let rows = entries.map { entry in
            [entry.occurredAt.formatted(.iso8601), entry.title, entry.note, entry.mood?.name ?? "",
             entry.emotions.map(\.name).joined(separator: ", "),
             entry.activities.map(\.name).joined(separator: ", "),
             entry.measurements.map { "\($0.name) \($0.formattedValue)" }.joined(separator: ", "),
             entry.tags.joined(separator: ", ")]
        }
        text = ([header] + rows).map { row in row.map(Self.field).joined(separator: ",") }.joined(separator: "\r\n")
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents, let text = String(data: data, encoding: .utf8) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.text = text
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }

    private static func field(_ value: String) -> String {
        // Preserve journal text as text in spreadsheet importers.
        let leading = value.drop(while: { $0.isWhitespace }).first
        let safe = leading.map { "=+-@".contains($0) } == true ? "'" + value : value
        return "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
