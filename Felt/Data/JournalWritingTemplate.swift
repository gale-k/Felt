import Foundation
import SwiftData

/// Saving a template leaves notes that previously used it untouched.
@Model
final class JournalWritingTemplate {
    private(set) var name = ""
    private(set) var text = ""

    init(name: String, text: String) {
        apply(name: name, text: text)
    }

    func apply(name: String, text: String) {
        self.name = name
        self.text = text
    }
}

extension FeltStore {
    static func saveWritingTemplate(name: String, text: String, editing existing: JournalWritingTemplate?,
                                    in context: ModelContext) throws {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw FeltStoreError.emptyName }
        try commit(in: context) {
            if let existing { existing.apply(name: name, text: text) }
            else { context.insert(JournalWritingTemplate(name: name, text: text)) }
        }
    }

    static func removeWritingTemplate(_ template: JournalWritingTemplate, in context: ModelContext) throws {
        try commit(in: context) { context.delete(template) }
    }
}
