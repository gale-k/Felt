import Foundation

private struct EntryDraft: Codable {
    var version = 1
    var content: EntryContent
}

extension FeltStore {
    // Only one editor can write the device draft. The lease is process-local so
    // an interrupted session never prevents the next launch from recovering it.
    private static var draftEditorID: UUID?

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

    static func claimDraft(entryID: UUID, for editorID: UUID, at location: URL? = nil) throws -> EntryContent {
        guard draftEditorID == nil || draftEditorID == editorID else { throw FeltStoreError.draftOccupied }
        guard let saved = try loadDraft(at: location), saved.entryID == entryID else { throw FeltStoreError.draftChanged }
        draftEditorID = editorID
        return saved
    }

    static func releaseDraft(for editorID: UUID) {
        if draftEditorID == editorID { draftEditorID = nil }
    }

    static func saveDraft(_ content: EntryContent?, entryID: UUID, editorID: UUID, at location: URL? = nil) throws {
        let saved = try loadDraft(at: location)
        if content == nil {
            // An editor closing or clearing a different draft cannot touch this one.
            guard draftEditorID == editorID, saved?.entryID == entryID else { return }
        } else if let saved {
            // A persisted draft can be edited only after claiming its latest revision.
            guard draftEditorID == editorID, saved.entryID == entryID else { throw FeltStoreError.draftOccupied }
        } else {
            guard draftEditorID == nil || draftEditorID == editorID else { throw FeltStoreError.draftOccupied }
        }
        try replaceDraft(with: content, at: location)
        if content != nil { draftEditorID = editorID }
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
