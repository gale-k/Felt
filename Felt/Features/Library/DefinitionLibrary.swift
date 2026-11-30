import SwiftData
import SwiftUI

/// Definitions can be revised or archived without touching historical records.
struct DefinitionLibrary: View {
    var body: some View {
        List {
            ForEach(TrackingKind.allCases) { kind in
                NavigationLink {
                    DefinitionCollection(kind: kind)
                } label: {
                    Label(kind.libraryTitle, systemImage: kind.libraryIcon)
                }
            }
        }
        .navigationTitle("Tracking library")
    }
}

private struct DefinitionCollection: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \TrackingDefinition.sortOrder) private var definitions: [TrackingDefinition]
    let kind: TrackingKind

    @State private var editor: DefinitionEditorRequest?
    @State private var problem: String?

    var body: some View {
        List {
            Section("Available") {
                if archived.isEmpty && active.isEmpty {
                    Text("Add \(kind.article) \(kind.rawValue) to use it when logging.")
                        .foregroundStyle(.secondary)
                } else if active.isEmpty {
                    Text("Restore an archived item to use it again.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(active, content: row)
                        .onMove(perform: moveActive)
                }
            }

            if !archived.isEmpty {
                Section("Archived") {
                    ForEach(archived, content: row)
                }
            }
        }
        .navigationTitle(kind.libraryTitle)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    let order = (items.last?.sortOrder ?? -1) + 1
                    editor = DefinitionEditorRequest(content: DefinitionContent(kind: kind, sortOrder: order))
                } label: {
                    Label("Add \(kind.rawValue)", systemImage: "plus")
                }
            }
            #if os(iOS)
            if active.count > 1 {
                ToolbarItem(placement: .secondaryAction) {
                    EditButton()
                }
            }
            #endif
        }
        .sheet(item: $editor) { request in
            DefinitionEditor(request: request)
        }
        .alert("Couldn’t update the library", isPresented: Binding(
            get: { problem != nil },
            set: { if !$0 { problem = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(problem ?? "")
        }
    }

    private var items: [TrackingDefinition] { definitions.filter { $0.kind == kind } }
    private var active: [TrackingDefinition] { items.filter { !$0.isArchived } }
    private var archived: [TrackingDefinition] { items.filter(\.isArchived) }

    private func row(_ definition: TrackingDefinition) -> some View {
        Button {
            editor = DefinitionEditorRequest(content: definition.content, definition: definition)
        } label: {
            HStack(spacing: 12) {
                DefinitionGlyph(definition: definition)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(definition.name)
                    if let subtitle = subtitle(for: definition) {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if definition.isFavorite {
                    Image(systemName: "star.fill")
                        .foregroundStyle(FeltTheme.identity)
                        .accessibilityLabel("Favourite")
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Edit", systemImage: "pencil") {
                editor = DefinitionEditorRequest(content: definition.content, definition: definition)
            }
            Button(definition.isFavorite ? "Remove Favourite" : "Favourite",
                   systemImage: definition.isFavorite ? "star.slash" : "star") {
                var content = definition.content
                content.isFavorite.toggle()
                update(content, editing: definition)
            }
            Button(definition.isArchived ? "Restore" : "Archive",
                   systemImage: definition.isArchived ? "arrow.uturn.backward" : "archivebox") {
                var content = definition.content
                content.isArchived.toggle()
                update(content, editing: definition)
            }
            if let index = active.firstIndex(where: { $0.id == definition.id }) {
                if index > 0 {
                    Button("Move Up", systemImage: "arrow.up") {
                        moveActive(from: IndexSet(integer: index), to: index - 1)
                    }
                }
                if index < active.count - 1 {
                    Button("Move Down", systemImage: "arrow.down") {
                        moveActive(from: IndexSet(integer: index), to: index + 2)
                    }
                }
            }
        }
    }

    private func subtitle(for definition: TrackingDefinition) -> String? {
        switch kind {
        case .mood:
            return "\(definition.category.name) · Score \(definition.category.score)"
        case .emotion, .activity:
            return definition.group.isEmpty ? nil : definition.group
        case .measurement:
            let config = definition.measurement
            let bounds = [config.min.map { "Min \($0.formatted())" },
                          config.max.map { "Max \($0.formatted())" }]
                .compactMap { $0 }
            let pieces = ([config.unit].filter { !$0.isEmpty } + bounds)
            return pieces.isEmpty ? nil : pieces.joined(separator: " · ")
        }
    }

    private func update(_ content: DefinitionContent, editing definition: TrackingDefinition) {
        do {
            try FeltStore.saveDefinition(content, editing: definition, in: context)
        } catch {
            problem = (error as? FeltStoreError)?.errorDescription ?? "Felt couldn’t save this change."
        }
    }

    private func moveActive(from source: IndexSet, to destination: Int) {
        var reordered = active
        reordered.move(fromOffsets: source, toOffset: destination)
        // Archived items retain their relative positions while the available list is reordered.
        var next = reordered.makeIterator()
        let all = items.map { definition in
            definition.isArchived ? definition : (next.next() ?? definition)
        }
        do {
            try FeltStore.reorderDefinitions(all, in: context)
        } catch {
            problem = "Felt couldn’t save this order."
        }
    }
}

struct DefinitionGlyph: View {
    let definition: TrackingDefinition

    var body: some View {
        if definition.kind == .mood {
            MoodGlyph(
                score: definition.category.score,
                colorHex: definition.colorHex.isEmpty ? definition.category.colorHex : definition.colorHex,
                icon: definition.icon,
                size: 34
            )
        } else {
            let tint = FeltTheme.color(definition.colorHex)
            Group {
                if !definition.icon.isEmpty && definition.icon.unicodeScalars.contains(where: { $0.properties.isEmojiPresentation || $0.value == 0xFE0F }) {
                    Text(definition.icon)
                        .lineLimit(1)
                } else {
                    Image(systemName: definition.icon.isEmpty ? definition.kind.libraryIcon : definition.icon)
                        .font(.subheadline)
                }
            }
            .foregroundStyle(FeltTheme.ink)
            .frame(width: 34, height: 34)
            .background(tint.opacity(0.18), in: RoundedRectangle(cornerRadius: 9))
        }
    }
}

extension TrackingKind {
    fileprivate var libraryTitle: String {
        switch self {
        case .mood: "Moods"
        case .emotion: "Emotions"
        case .activity: "Activities"
        case .measurement: "Measurements"
        }
    }

    fileprivate var libraryIcon: String {
        switch self {
        case .mood: "face.smiling"
        case .emotion: "heart"
        case .activity: "circle.grid.2x2"
        case .measurement: "ruler"
        }
    }

    fileprivate var article: String {
        switch self {
        case .mood, .measurement: "a"
        case .emotion, .activity: "an"
        }
    }
}
