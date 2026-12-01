import SwiftData
import SwiftUI

/// Both settings pages edit the same persistent preferences used by the
/// composer and library sheets. Preview choices are transient.
struct TrackingSelectionSettings: View {
    enum Page { case appearance, logging }

    @Environment(\.modelContext) private var context
    @Query private var preferences: [TrackingPreferences]
    @State private var problem: String?
    @AppStorage("felt.logging.emotionSubgroups") private var emotionSubgroups = false
    let page: Page

    var body: some View {
        Form {
            ForEach(TrackingKind.selectableKinds) { kind in
                Section(kind.selectionTitle) {
                    switch page {
                    case .appearance:
                        Picker("Style", selection: setting(\.style, for: kind)) {
                            ForEach(SelectionStyle.allCases) { style in
                                Text(style.title).tag(style)
                            }
                        }
                        .pickerStyle(.segmented)
                        .accessibilityLabel("\(kind.selectionTitle) style")
                        SelectionStylePreview(kind: kind, style: configuration(for: kind).style)
                    case .logging:
                        if kind == .emotion {
                            Toggle("Show emotion subgroups", isOn: $emotionSubgroups)
                            if !emotionSubgroups {
                                LoggingGroupSettings(groupID: "emotions")
                            }
                        }
                        NavigationLink("Manage \(kind.selectionTitle.lowercased()) groups") {
                            TrackingGroupLibrary(kind: kind)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle(page == .appearance ? "Selection Styles" : "Logging")
        .alert("Couldn’t save the preference", isPresented: Binding(
            get: { problem != nil }, set: { if !$0 { problem = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(problem ?? "")
        }
    }

    private func configuration(for kind: TrackingKind) -> SelectionConfiguration {
        preferences.first?.configuration(for: kind) ?? .defaults(for: kind)
    }

    private func setting<Value>(_ field: WritableKeyPath<SelectionConfiguration, Value>, for kind: TrackingKind) -> Binding<Value> {
        Binding {
            configuration(for: kind)[keyPath: field]
        } set: { value in
            guard let record = preferences.first else { return }
            var revised = record.configuration(for: kind)
            revised[keyPath: field] = value
            do {
                try FeltStore.saveSelectionConfiguration(revised, for: kind, preferences: record, in: context)
            } catch {
                problem = error.localizedDescription
            }
        }
    }
}

private struct SelectionStylePreview: View {
    let kind: TrackingKind
    let style: SelectionStyle
    @State private var selected: Set<UUID> = []

    private var options: [TrackingOption] {
        let ids = StarterDefinitions.quickIDs(for: kind).prefix(3)
        return ids.compactMap { id in
            guard let item = StarterDefinitions.all.first(where: { $0.id == id }) else { return nil }
            let group = StarterDefinitions.groups.first { $0.kind == kind && $0.content.name == item.content.group }
            return TrackingOption(id: id, name: item.content.name, icon: item.content.icon,
                                  colorHex: group?.content.colorHex ?? "", fallback: kind.selectionSymbol)
        }
    }

    var body: some View {
        SelectableTrackingItems(options: options, selectedIDs: selected, style: style,
                                identifierPrefix: "preview.\(kind.rawValue)") { id in
            if !selected.insert(id).inserted { selected.remove(id) }
        }
        .padding(.vertical, 5)
    }
}
