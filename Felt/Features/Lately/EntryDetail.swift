import SwiftData
import SwiftUI

/// Looks up the current persisted record so edits appear immediately when the nested composer closes.
struct EntryDetail: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.sensitivePolicy) private var privacy
    @Environment(PrivateJournalAccess.self) private var privateAccess
    @Query private var entries: [JournalEntry]
    @State private var composer: EntryComposerRequest?
    @State private var confirmingDeletion = false
    @State private var error: String?
    #if os(iOS)
    @State private var confirmsHealth = false
    @State private var healthTask: Task<Void, Never>?
    @State private var healthStatus: String?
    #endif

    init(entryID: UUID) {
        _entries = Query(filter: #Predicate<JournalEntry> { $0.id == entryID })
    }

    var body: some View {
        let entry = entries.first
        let accessible = entry.flatMap { entry in
            privacy.allows(entry.content, on: .journal, unlocked: privateAccess.isUnlocked, readable: entry.historyIsReadable)
                ? entry : nil
        }
        NavigationStack {
            Group {
                if let entry = accessible {
                    let content = entry.content
                    FeltPage {
                        FeltHeading(title: content.title.isEmpty && !content.note.isEmpty ? "Journal note" : content.displayTitle,
                                    subtitle: content.occurredAt.formatted(date: .complete, time: .shortened),
                                    accent: FeltTheme.lately)
                        if !entry.historyIsReadable {
                            FeltEmpty(title: "Some observations are unavailable",
                                      description: "This entry’s observation history couldn’t be opened.",
                                      symbol: "exclamationmark.circle", accent: FeltTheme.lately)
                        }
                        if let mood = content.mood {
                            FeltCard(background: FeltTheme.latelyWash) {
                                HStack(spacing: 10) {
                                    MoodGlyph(score: mood.score, colorHex: mood.colorHex, icon: mood.icon)
                                    Label(mood.name, systemImage: "face.smiling")
                                        .labelStyle(.titleOnly)
                                        .font(.headline)
                                }
                            }
                        }
                        if !content.note.isEmpty {
                            FeltCard {
                                Text(content.note)
                                    .foregroundStyle(FeltTheme.ink)
                                    .textSelection(.enabled)
                            }
                        }
                        if let attachments = content.attachments, !attachments.isEmpty {
                            FeltCard {
                                Text("Attachments").font(.headline)
                                JournalAttachmentRows(items: attachments, previewsRequireUnlock: privacy.containsSensitiveContent(content))
                            }
                        }
                        if let importantDay = content.importantDay {
                            detailBlock("Important day", lines: [importantDay])
                        }
                        detailBlock("Emotions", lines: content.emotions.map { emotion in
                            if let intensity = emotion.intensity { return "\(emotion.name) · \(intensity)/5" }
                            return emotion.name
                        })
                        detailBlock("Activities", lines: content.activities.map { activity in
                            activity.note.isEmpty ? activity.name : "\(activity.name) · \(activity.note)"
                        })
                        detailBlock("Measurements", lines: content.measurements.map { "\($0.name) · \($0.formattedValue)" })
                        detailBlock("Tags", lines: content.tags)
                        if content.isFavorite || content.isPinned {
                            Text([content.isFavorite ? "Favourite" : nil, content.isPinned ? "Pinned" : nil]
                                .compactMap { $0 }.joined(separator: " • "))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(FeltTheme.lately)
                        }
                    }
                } else if entry != nil {
                    PrivateRecordsLocked()
                } else {
                    ContentUnavailableView("Entry unavailable", systemImage: "book.closed")
                }
            }
            .navigationTitle("Journal entry")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }.accessibilityIdentifier("journal.close")
                }
                if let entry = accessible {
                    ToolbarItem(placement: .primaryAction) {
                        Menu {
                            Button("Duplicate", systemImage: "plus.square.on.square") {
                                composer = .duplicate(entry: entry)
                            }
                            .disabled(!entry.historyIsReadable)
                            if privacy.allows(entry.content, on: .sharedReport, readable: entry.historyIsReadable) {
                                ShareLink(item: sharingText(entry.content))
                            }
                            #if os(iOS)
                            if privateAccess.isUnlocked && privacy.canSendSexualActivity(entry.content) && SexualActivityHealth.isAvailable {
                                Button("Send Sexual Activity to Apple Health", systemImage: "heart.text.square") { confirmsHealth = true }
                                    .disabled(healthTask != nil)
                            }
                            #endif
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                confirmingDeletion = true
                            }
                            .accessibilityIdentifier("journal.delete")
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .accessibilityLabel("Entry actions")
                        }
                        .accessibilityIdentifier("journal.actions")
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Edit") { composer = .edit(entry: entry) }
                            .disabled(!entry.historyIsReadable)
                            .accessibilityIdentifier("journal.edit")
                    }
                }
            }
        }
        .modifier(PrivateScreenCover())
        .sheet(item: $composer) { request in
            EntryComposer(request: request)
            #if os(macOS)
            .frame(minWidth: 650, minHeight: 620)
            #endif
        }
        .alert("Delete this entry?", isPresented: $confirmingDeletion) {
            Button("Cancel", role: .cancel) {}
            Button("Delete Entry", role: .destructive) {
                if let entry = accessible { delete(entry) }
            }
            .accessibilityIdentifier("journal.confirmDelete")
        } message: {
            Text("This will remove the entry and its observations from your journal.")
        }
        .alert("Felt couldn’t delete the entry", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: {
            Text(error ?? "")
        }
        #if os(iOS)
        .confirmationDialog("Save Sexual Activity to Apple Health?", isPresented: $confirmsHealth, titleVisibility: .visible) {
            if let accessible {
                ForEach(SexualActivityHealth.Protection.allCases, id: \.rawValue) { protection in
                    Button(protection.rawValue) { sendToHealth(accessible.content, protection: protection) }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Apple Health receives the entry’s date and time and your protection choice.")
        }
        .alert("Apple Health", isPresented: Binding(
            get: { healthStatus != nil }, set: { if !$0 { healthStatus = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: { Text(healthStatus ?? "") }
        .onChange(of: privateAccess.isUnlocked) { _, unlocked in
            if !unlocked {
                healthTask?.cancel()
                healthStatus = nil
                confirmsHealth = false
            }
        }
        .onDisappear { healthTask?.cancel() }
        #endif
    }

    #if os(iOS)
    private func sendToHealth(_ content: EntryContent, protection: SexualActivityHealth.Protection) {
        guard privateAccess.isUnlocked, healthTask == nil, privacy.canSendSexualActivity(content) else { return }
        healthTask = Task {
            defer { healthTask = nil }
            do {
                let sent = try await SexualActivityHealth.send(entryID: content.entryID, date: content.occurredAt, protection: protection)
                if !Task.isCancelled && privateAccess.isUnlocked {
                    healthStatus = sent ? "Saved Sexual Activity." : "A matching record is already in Apple Health."
                }
            } catch {
                if !Task.isCancelled && privateAccess.isUnlocked { healthStatus = error.localizedDescription }
            }
        }
    }
    #endif

    @ViewBuilder
    private func detailBlock(_ title: String, lines: [String]) -> some View {
        if !lines.isEmpty {
            FeltCard {
                Text(title).font(.headline).foregroundStyle(FeltTheme.ink)
                Text(lines.joined(separator: " • ")).foregroundStyle(FeltTheme.mutedInk)
            }
        }
    }

    private func sharingText(_ content: EntryContent) -> String {
        // The system share sheet opens only when the user chooses to share this entry.
        var lines = [content.displayTitle, content.occurredAt.formatted(date: .long, time: .shortened)]
        if let mood = content.mood { lines.append("Mood: \(mood.name)") }
        if !content.note.isEmpty, content.note != content.displayTitle { lines.append(content.note) }
        if !content.emotions.isEmpty { lines.append("Emotions: \(content.emotions.map(\.name).joined(separator: ", "))") }
        if !content.activities.isEmpty { lines.append("Activities: \(content.activities.map(\.name).joined(separator: ", "))") }
        if !content.measurements.isEmpty { lines.append(content.measurements.map { "\($0.name): \($0.formattedValue)" }.joined(separator: "\n")) }
        if !content.tags.isEmpty { lines.append("Tags: \(content.tags.joined(separator: ", "))") }
        return lines.joined(separator: "\n\n")
    }

    private func delete(_ entry: JournalEntry) {
        do {
            try FeltStore.delete(entry, in: context)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
