import SwiftData
import SwiftUI

/// Looks up the current persisted record so edits appear immediately when the nested composer closes.
struct EntryDetail: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var entries: [JournalEntry]
    @State private var composer: EntryComposerRequest?
    @State private var confirmingDeletion = false
    @State private var error: String?

    init(entryID: UUID) {
        _entries = Query(filter: #Predicate<JournalEntry> { $0.id == entryID })
    }

    var body: some View {
        NavigationStack {
            Group {
                if let entry = entries.first {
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
                if let entry = entries.first {
                    ToolbarItem(placement: .primaryAction) {
                        Menu {
                            Button("Duplicate", systemImage: "plus.square.on.square") {
                                composer = .duplicate(entry: entry)
                            }
                            .disabled(!entry.historyIsReadable)
                            ShareLink(item: sharingText(entry.content))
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
        .sheet(item: $composer) { request in
            EntryComposer(request: request)
            #if os(macOS)
            .frame(minWidth: 650, minHeight: 620)
            #endif
        }
        .alert("Delete this entry?", isPresented: $confirmingDeletion) {
            Button("Cancel", role: .cancel) {}
            Button("Delete Entry", role: .destructive) {
                if let entry = entries.first { delete(entry) }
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
    }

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
