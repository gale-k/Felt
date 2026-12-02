import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct FeltBackupSettings: View {
    @Environment(\.modelContext) private var context
    @Environment(PrivateJournalAccess.self) private var privateAccess
    @State private var encryptsBackup = true
    @State private var password = ""
    @State private var confirmation = ""
    @State private var restorePassword = ""
    @State private var document: FeltBackupDocument?
    @State private var openedFile: FeltBackupFile?
    @State private var preview: FeltBackup?
    @State private var exportsFile = false
    @State private var opensFile = false
    @State private var working = false
    @State private var message: String?

    var body: some View {
        Form {
            Section {
                Toggle("Encrypt with a password", isOn: $encryptsBackup)
                    .accessibilityIdentifier("backup.encrypt")
                if encryptsBackup {
                    SecureField("Backup password", text: $password)
                    SecureField("Confirm password", text: $confirmation)
                }
                Button("Save Backup") { createBackup() }
                    .disabled(working || (encryptsBackup && (password.isEmpty || confirmation != password)))
                    .accessibilityIdentifier("backup.save")
            } header: {
                Text("iCloud Drive")
            } footer: {
                Text("Choose iCloud Drive when saving. A backup includes private entries and attachments. Keep the password somewhere safe so you can restore the file later.")
            }
            Section {
                Button("Choose Backup File") { opensFile = true }
                    .disabled(working)
                    .accessibilityIdentifier("backup.choose")
                if openedFile?.needsPassword == true && preview == nil {
                    SecureField("Password for this backup", text: $restorePassword)
                    Button("Open Backup") { decodePreview() }
                        .disabled(restorePassword.isEmpty || working)
                }
                if let preview {
                    LabeledContent("Backup date", value: preview.createdAt.formatted(date: .abbreviated, time: .shortened))
                    LabeledContent("Journal entries", value: preview.entries.count.formatted())
                    LabeledContent("Habits", value: preview.habits.count.formatted())
                    Button("Restore Backup") { restore(preview) }.disabled(working)
                    Button("Cancel Restore", role: .cancel) { clearRestore() }.disabled(working)
                }
            } header: {
                Text("Restore")
            } footer: {
                Text("Restore adds missing entries, habits and log items needed by those habits. An untouched library also gets its tracking settings from the backup. Recovered records can reappear on your other devices when iCloud Sync runs.")
            }
            if working { ProgressView() }
        }
        .formStyle(.grouped)
        .navigationTitle("iCloud Backup")
        .fileExporter(isPresented: $exportsFile, document: document, contentType: .json,
                      defaultFilename: "Felt Backup " + Date.now.formatted(.iso8601.year().month().day())) { result in
            document = nil
            switch result {
            case .success: message = "Backup saved to the location you selected."
            case .failure(let error): report(error)
            }
        }
        .fileImporter(isPresented: $opensFile, allowedContentTypes: [.json]) { result in
            open(result)
        }
        .alert("Felt Backup", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message ?? "")
        }
    }

    private func createBackup() {
        let encryptionPassword = encryptsBackup ? password : nil
        working = true
        Task {
            defer { working = false }
            do {
                let backup = try FeltStore.makeBackup(in: context)
                guard try await authorizePrivateRecords(in: backup) else { return }
                let data = try await Task.detached(priority: .userInitiated) {
                    try JSONEncoder().encode(FeltBackupFile(backup: backup, password: encryptionPassword))
                }.value
                password = ""
                confirmation = ""
                document = FeltBackupDocument(data: data)
                exportsFile = true
            } catch { report(error) }
        }
    }

    private func open(_ result: Result<URL, Error>) {
        clearRestore()
        working = true
        Task {
            defer { working = false }
            do {
                let url = try result.get()
                let file = try await Task.detached(priority: .userInitiated) { try FeltBackupFile.read(at: url) }.value
                if file.needsPassword { openedFile = file }
                else { try await loadPreview(from: file, password: nil) }
            } catch { report(error) }
        }
    }

    private func decodePreview() {
        guard let file = openedFile else { return }
        let password = restorePassword
        working = true
        Task {
            defer { working = false }
            do { try await loadPreview(from: file, password: password) }
            catch { report(error) }
        }
    }

    private func loadPreview(from file: FeltBackupFile, password: String?) async throws {
        let backup = try await Task.detached(priority: .userInitiated) { try file.open(password: password) }.value
        try FeltStore.validateBackup(backup)
        guard try await authorizePrivateRecords(in: backup) else { return }
        preview = backup
        restorePassword = ""
        openedFile = nil
    }

    private func restore(_ backup: FeltBackup) {
        working = true
        Task {
            defer { working = false }
            do {
                // The private session may have locked while the preview was open.
                guard try await authorizePrivateRecords(in: backup) else { return }
                let result = try FeltStore.restoreBackup(backup, in: context)
                clearRestore()
                var details = ["Added \(result.entries) journal entries, \(result.habits) habits and \(result.completions) habit completions."]
                if result.restoredLibrary { details.append("Tracking settings restored.") }
                if result.restoredLogItems > 0 { details.append("Restored \(result.restoredLogItems) linked log items.") }
                if !result.goalsWithUnavailableLogItems.isEmpty {
                    let goals = result.goalsWithUnavailableLogItems.map { goal in
                        guard !goal.knownPublicItemNames.isEmpty else { return goal.name }
                        return "\(goal.name) (\(goal.knownPublicItemNames.formatted(.list(type: .and))))"
                    }
                    details.append("In Grow, open Choose log items to review \(goals.formatted(.list(type: .and))).")
                }
                message = details.joined(separator: "\n\n")
            } catch { report(error) }
        }
    }

    private func authorizePrivateRecords(in backup: FeltBackup) async throws -> Bool {
        guard backup.entries.contains(where: { $0.content.isPrivate == true }) else { return true }
        try await privateAccess.unlock()
        return privateAccess.isUnlocked
    }

    private func clearRestore() {
        openedFile = nil
        preview = nil
        restorePassword = ""
    }

    private func report(_ error: Error) {
        if case CocoaError.userCancelled = error { return }
        message = error.localizedDescription
    }
}
