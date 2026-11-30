import Foundation

private struct EntryDraft: Codable {
    var version = 1
    var content: EntryContent
}

extension FeltStore {
    // A separate file keeps a single-device draft out of the synced journal
    // schema. Atomic replacement leaves either the previous or the latest draft.
    static func loadDraft(at location: URL? = nil) throws -> EntryContent? {
        #if DEBUG
        if location == nil, useIsolatedTestDraft { return isolatedTestDraft }
        #endif
        let url = try location ?? draftURL()
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
        let draft = try JSONDecoder().decode(EntryDraft.self, from: data)
        guard draft.version == 1 else { throw FeltStoreError.unsupportedDraft }
        return draft.content
    }

    static func saveDraft(_ content: EntryContent?, ownedBy entryID: UUID, at location: URL? = nil) throws {
        // A second window must never overwrite or clear the first window's draft.
        if let saved = try loadDraft(at: location), saved.entryID != entryID {
            if content == nil { return }
            throw FeltStoreError.draftOccupied
        }
        try replaceDraft(with: content, at: location)
    }

    private static func replaceDraft(with content: EntryContent?, at location: URL?) throws {
        #if DEBUG
        if location == nil, useIsolatedTestDraft {
            isolatedTestDraft = content
            return
        }
        #endif
        let url = try location ?? draftURL()
        guard let content else {
            do {
                try FileManager.default.removeItem(at: url)
            } catch CocoaError.fileNoSuchFile {
                // Clearing a draft after an interrupted save is idempotent.
            }
            return
        }

        var directory = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var resourceValues = URLResourceValues()
        resourceValues.isExcludedFromBackup = true
        try directory.setResourceValues(resourceValues)
        let data = try JSONEncoder().encode(EntryDraft(content: content))
        #if os(iOS)
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        #else
        try data.write(to: url, options: .atomic)
        #endif
    }

    private static func draftURL() throws -> URL {
        try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        )
        .appending(path: "Felt Drafts", directoryHint: .isDirectory)
        .appending(path: "current.json", directoryHint: .notDirectory)
    }

    #if DEBUG
    // UI tests exercise draft behavior without reading or clearing a real draft.
    private static var useIsolatedTestDraft: Bool {
        ProcessInfo.processInfo.arguments.contains("--uitesting-memory")
    }
    #endif
}
