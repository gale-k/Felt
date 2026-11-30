import SwiftUI

/// A searchable multi-select list keeps long tracking libraries out of the quick-entry form.
struct DefinitionPicker: View {
    let title: String
    let definitions: [TrackingDefinition]
    let onSelect: (TrackingDefinition) -> Void
    @State private var selectedIDs: Set<UUID>
    @State private var search = ""

    init(
        title: String,
        definitions: [TrackingDefinition],
        selectedIDs: Set<UUID>,
        onSelect: @escaping (TrackingDefinition) -> Void
    ) {
        self.title = title
        self.definitions = definitions
        self.onSelect = onSelect
        _selectedIDs = State(initialValue: selectedIDs)
    }

    var body: some View {
        List {
            if matches.isEmpty {
                if search.isEmpty {
                    ContentUnavailableView("No definitions", systemImage: "tray", description: Text("Add items in Settings."))
                } else {
                    ContentUnavailableView.search(text: search)
                }
            } else {
                if !favorites.isEmpty {
                    Section("Favourites") {
                        ForEach(favorites, content: row)
                    }
                }
                ForEach(groups.keys.sorted(), id: \.self) { group in
                    Section(group.isEmpty ? "Ungrouped" : group) {
                        ForEach(groups[group, default: []], content: row)
                    }
                }
            }
        }
        .searchable(text: $search)
        .navigationTitle(title)
    }

    private var matches: [TrackingDefinition] {
        guard !search.isEmpty else { return definitions }
        return definitions.filter {
            $0.name.localizedStandardContains(search) || $0.group.localizedStandardContains(search)
        }
    }

    private var favorites: [TrackingDefinition] { matches.filter(\.isFavorite) }
    private var groups: [String: [TrackingDefinition]] {
        Dictionary(grouping: matches.filter { !$0.isFavorite }, by: \.group)
    }

    private func row(_ definition: TrackingDefinition) -> some View {
        let isSelected = selectedIDs.contains(definition.id)
        return Button {
            if isSelected {
                selectedIDs.remove(definition.id)
            } else {
                selectedIDs.insert(definition.id)
            }
            onSelect(definition)
        } label: {
            HStack(spacing: 12) {
                DefinitionGlyph(definition: definition)
                    .accessibilityHidden(true)
                Text(definition.name)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(FeltTheme.identity)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
            .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
