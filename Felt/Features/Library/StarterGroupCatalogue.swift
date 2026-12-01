import SwiftData
import SwiftUI

/// Suggested groups are a preview until the chosen items are committed.
struct StarterGroupCatalogue: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.sensitivePolicy) private var privacy
    @Environment(PrivateJournalAccess.self) private var privateAccess
    @Query private var groups: [TrackingGroup]
    @Query private var definitions: [TrackingDefinition]
    @Query private var bindings: [TrackingCatalogueBinding]
    @Query private var memberships: [ActivityGroupMembership]
    @Query private var exclusions: [ActivityGroupExclusion]
    @State private var search = ""

    private var library: TrackingCatalogueLibrary {
        TrackingCatalogueLibrary(definitions: definitions, groups: groups, bindings: bindings,
                                 memberships: memberships, exclusions: exclusions)
    }

    var body: some View {
        let results = matchingGroups
        let library = library
        NavigationStack {
            List {
                if results.isEmpty {
                    ContentUnavailableView.search(text: search)
                }
                ForEach(results) { preset in
                    NavigationLink {
                        StarterGroupDetail(preset: preset, library: library, onSave: { dismiss() })
                    } label: {
                        row(preset, library: library)
                    }
                    .accessibilityIdentifier("catalogue.group.\(preset.key)")
                }
            }
            .navigationTitle("Suggested groups")
            .searchable(text: $search, prompt: "Find groups or activities")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
        .modifier(PrivateScreenCover())
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 580)
        #endif
    }

    private var matchingGroups: [StarterTrackingCatalogue.Group] {
        let term = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return StarterTrackingCatalogue.bundled.groups.filter { preset in
            term.isEmpty || [preset.name, preset.description].contains { $0.localizedStandardContains(term) }
                || StarterTrackingCatalogue.items(in: preset).contains { item in
                    item.names.contains { $0.localizedStandardContains(term) }
                }
        }
    }

    private func row(_ preset: StarterTrackingCatalogue.Group, library: TrackingCatalogueLibrary) -> some View {
        let items = StarterTrackingCatalogue.items(in: preset)
        let enabled = library.canShowSelections(in: preset, privacy: privacy, unlocked: privateAccess.isUnlocked)
            ? items.filter { library.isEnabled($0, in: preset) }.count : 0
        return VStack(alignment: .leading, spacing: 8) {
            Label(preset.name, systemImage: preset.icon)
                .font(.headline)
            Text(preset.description)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            HStack(spacing: 9) {
                ForEach(items.prefix(4)) { item in
                    TrackingIcon(value: item.icon, fallback: preset.icon)
                        .frame(width: 22, height: 22)
                        .accessibilityHidden(true)
                }
                Spacer(minLength: 4)
                Text(enabled == 0 ? "\(items.count) activities" : "\(enabled) of \(items.count) enabled")
                    .font(.caption)
            }
            .foregroundStyle(FeltTheme.trackingInk(preset.color, onDark: colorScheme == .dark))
        }
        .padding(.vertical, 5)
        .accessibilityElement(children: .combine)
    }

    @Environment(\.colorScheme) private var colorScheme
}

private struct StarterGroupDetail: View {
    @Environment(\.modelContext) private var context
    @Environment(\.sensitivePolicy) private var privacy
    @Environment(PrivateJournalAccess.self) private var privateAccess
    @State private var changes: [UUID: Bool] = [:]
    @State private var problem: String?
    let preset: StarterTrackingCatalogue.Group
    let library: TrackingCatalogueLibrary
    let onSave: () -> Void

    private var items: [StarterTrackingCatalogue.Item] { StarterTrackingCatalogue.items(in: preset) }

    private var canShow: Bool {
        library.canShowSelections(in: preset, privacy: privacy, unlocked: privateAccess.isUnlocked)
    }

    var body: some View {
        let enabled = Set(items.filter { library.isEnabled($0, in: preset) }.map(\.id))
        // A second tap undoes the edit. Only changed placements go to the save
        // transaction, so backing out leaves the current library alone.
        let selected = Set(items.map(\.id).filter { changes[$0] ?? enabled.contains($0) })
        Group {
            if canShow { itemPicker(enabled: enabled, selected: selected) }
            else { PrivateRecordsLocked() }
        }
        .background(FeltTheme.canvas)
        .navigationTitle(preset.name)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                if canShow {
                    Button(library.group(for: preset)?.isArchived == false ? "Save Changes" : "Add Group") {
                        save(enabled: enabled, selected: selected)
                    }
                    .disabled(selected == enabled)
                    .accessibilityIdentifier("catalogue.add")
                }
            }
        }
        .onChange(of: canShow) { _, allowed in if !allowed { changes = [:] } }
        .alert("Couldn’t save activities", isPresented: Binding(
            get: { problem != nil }, set: { if !$0 { problem = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: { Text(problem ?? "") }
    }

    private func itemPicker(enabled: Set<UUID>, selected: Set<UUID>) -> some View {
        let allIDs = Set(items.map(\.id))
        let allSelected = selected == allIDs
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Label(preset.description, systemImage: preset.icon)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("Checked activities appear in this group when logging.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button(allSelected ? "Deselect All" : "Select All") {
                    let changedIDs = enabled.symmetricDifference(allSelected ? [] : allIDs)
                    changes = Dictionary(uniqueKeysWithValues: changedIDs.map { ($0, !allSelected) })
                }
                .accessibilityIdentifier("catalogue.selectAll")
                tiles(items, selected: selected) { id in
                    let next = !selected.contains(id)
                    changes[id] = next == enabled.contains(id) ? nil : next
                }
            }
            .frame(maxWidth: 640, alignment: .leading)
            .padding(20)
            .frame(maxWidth: .infinity)
        }
    }

    private func save(enabled: Set<UUID>, selected: Set<UUID>) {
        guard canShow, enabled != selected else { return }
        do {
            try FeltStore.enableCatalogueGroup(preset, itemIDs: selected.subtracting(enabled),
                                               disabling: enabled.subtracting(selected), in: context)
            onSave()
        } catch { problem = error.localizedDescription }
    }

    // Preview the user's own icon and label for a reused definition.
    private func tiles(_ items: [StarterTrackingCatalogue.Item], selected: Set<UUID>,
                       toggle: @escaping (UUID) -> Void) -> some View {
        let options = items.map { item in
            let existing = library.definition(for: item)
            return TrackingOption(id: item.id, name: existing?.name ?? item.name, icon: existing?.icon ?? item.icon,
                                  colorHex: existing?.colorHex.isEmpty == false ? (existing?.colorHex ?? item.color) : item.color,
                                  fallback: preset.icon)
        }
        return SelectableTrackingItems(options: options, selectedIDs: selected, style: .tiles,
                                       identifierPrefix: "catalogue.item", dense: true, onToggle: toggle)
    }
}
