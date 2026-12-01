import SwiftUI

enum LoggingExpansion: String, Codable, CaseIterable, Identifiable {
    case expanded, collapsed, remember
    var id: Self { self }
    var title: String {
        switch self {
        case .expanded: "Always expanded"
        case .collapsed: "Collapsed by default"
        case .remember: "Remember last state"
        }
    }
}

enum LoggingItemOrder: String, Codable, CaseIterable, Identifiable {
    case library, favourites, recent
    var id: Self { self }
    var title: String {
        switch self {
        case .library: "Library order"
        case .favourites: "Favourites first"
        case .recent: "Recently used first"
        }
    }
}

/// Preferences are keyed by stable group identity so renaming or moving a group
/// does not reset its quick-logging presentation.
struct LoggingGroupOptions: Codable {
    var expansion: LoggingExpansion = .remember
    var lastExpanded: Bool?
    var itemOrder: LoggingItemOrder = .library
    var abbreviated = true
    var hidden = false

    static func key(_ id: String) -> String { "felt.logging.groups.\(id)" }

    init() {}

    init(data: Data) {
        self = (try? JSONDecoder().decode(Self.self, from: data)) ?? Self()
    }

    var encoded: Data { (try? JSONEncoder().encode(self)) ?? Data() }
}

struct LoggingGroupSettings: View {
    @AppStorage private var stored: Data

    init(groupID: String) {
        _stored = AppStorage(wrappedValue: Data(), LoggingGroupOptions.key(groupID))
    }

    var body: some View {
        Picker("Expansion", selection: binding(\.expansion)) {
            ForEach(LoggingExpansion.allCases) { Text($0.title).tag($0) }
        }
        Picker("Item order", selection: binding(\.itemOrder)) {
            ForEach(LoggingItemOrder.allCases) { Text($0.title).tag($0) }
        }
        Toggle("Limit initial items", isOn: binding(\.abbreviated))
        Toggle("Hide from quick logging", isOn: binding(\.hidden))
    }

    private func binding<Value>(_ field: WritableKeyPath<LoggingGroupOptions, Value>) -> Binding<Value> {
        Binding {
            LoggingGroupOptions(data: stored)[keyPath: field]
        } set: { value in
            var options = LoggingGroupOptions(data: stored)
            options[keyPath: field] = value
            stored = options.encoded
        }
    }
}

/// The composer owns selection. This view owns only the presentation of one group.
struct LoggingGroup: View {
    @AppStorage private var stored: Data
    @State private var expandedOverride: Bool?
    @State private var showAll = false
    let section: LoggingSection
    let library: TrackingSelection
    let usage: TrackingUsage
    let style: SelectionStyle
    let selected: Set<UUID>
    let searching: Bool
    let initiallyCollapsed: Bool
    let limit: Int
    let onToggle: (UUID) -> Void
    var onAdd: (() -> Void)?

    init(section: LoggingSection, library: TrackingSelection, usage: TrackingUsage, style: SelectionStyle,
         selected: Set<UUID>, searching: Bool, initiallyCollapsed: Bool = false, limit: Int = 8,
         onToggle: @escaping (UUID) -> Void, onAdd: (() -> Void)? = nil) {
        self.section = section
        self.library = library
        self.usage = usage
        self.style = style
        self.selected = selected
        self.searching = searching
        self.initiallyCollapsed = initiallyCollapsed
        self.limit = limit
        self.onToggle = onToggle
        self.onAdd = onAdd
        _stored = AppStorage(wrappedValue: Data(), LoggingGroupOptions.key(section.id))
    }

    var body: some View {
        let options = LoggingGroupOptions(data: stored)
        let chosen = section.items.filter { selected.contains($0.id) }
        let expanded = searching || (!options.hidden && isExpanded(options))
        if searching || !options.hidden || !chosen.isEmpty {
            VStack(alignment: .leading, spacing: 7) {
                header(options: options, expanded: expanded, count: chosen.count)
                if expanded {
                    expandedItems(options: options, chosen: chosen)
                } else if !chosen.isEmpty {
                    choices(chosen, style: .pills, suffix: "summary", remove: true)
                }
            }
            .padding(style == .circles ? 12 : 0)
            .background(style == .circles ? FeltTheme.surface : .clear, in: .rect(cornerRadius: 18))
            .accessibilityElement(children: .contain)
        }
    }

    private func isExpanded(_ options: LoggingGroupOptions) -> Bool {
        switch options.expansion {
        case .expanded: true
        case .collapsed: expandedOverride ?? false
        case .remember: options.lastExpanded ?? !initiallyCollapsed
        }
    }

    private func header(options: LoggingGroupOptions, expanded: Bool, count: Int) -> some View {
        HStack(spacing: 4) {
            if searching || options.expansion == .expanded || options.hidden {
                title(count: count)
            } else {
                Button {
                    if options.expansion == .remember {
                        var revised = options
                        revised.lastExpanded = !expanded
                        stored = revised.encoded
                    } else {
                        expandedOverride = !expanded
                    }
                } label: {
                    HStack {
                        title(count: count)
                        Image(systemName: expanded ? "chevron.down" : "chevron.forward")
                            .font(.caption.weight(.semibold))
                            .accessibilityHidden(true)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(section.title)
                .accessibilityValue("\(count) selected, \(expanded ? "expanded" : "collapsed")")
                .accessibilityIdentifier("composer.group.heading.\(section.id)")
            }

            if !searching, !options.hidden, let onAdd {
                Button(action: onAdd) {
                    Image(systemName: "plus").font(.subheadline.weight(.semibold))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(FeltTheme.identity)
                .accessibilityLabel("Add to \(section.title)")
            }
        }
    }

    private func title(count: Int) -> some View {
        HStack(spacing: 8) {
            TrackingIcon(value: section.icon, fallback: library.kind.selectionSymbol)
                .font(.subheadline)
                .frame(width: 19, height: 19)
                .foregroundStyle(FeltTheme.identity)
            Text(section.title)
                .font(.headline)
                .foregroundStyle(FeltTheme.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 4)
            if count > 0 {
                Text(count.formatted())
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(FeltTheme.mutedInk)
            }
        }
        .frame(minHeight: 44)
    }

    @ViewBuilder
    private func expandedItems(options: LoggingGroupOptions, chosen: [TrackingDefinition]) -> some View {
        let ordered = orderedItems(options.itemOrder)
        let shown = !searching && !showAll && options.abbreviated && ordered.count > limit + 1
            ? Array(ordered.prefix(limit)) : ordered
        let shownIDs = Set(shown.map(\.id))
        let hiddenSelections = chosen.filter { !shownIDs.contains($0.id) }

        if !hiddenSelections.isEmpty { choices(hiddenSelections, style: .pills, suffix: "summary", remove: true) }
        if !shown.isEmpty { choices(shown, style: style, suffix: "items") }
        if shown.count < ordered.count {
            Button {
                showAll = true
            } label: {
                Label("Show \(ordered.count - shown.count) more", systemImage: "chevron.down")
                    .font(.subheadline.weight(.medium))
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(FeltTheme.identity)
            .accessibilityIdentifier("composer.group.more.\(section.id)")
        }
    }

    private func choices(_ items: [TrackingDefinition], style: SelectionStyle, suffix: String, remove: Bool = false) -> some View {
        SelectableTrackingItems(options: items.map(library.option), selectedIDs: selected, style: style,
                                identifierPrefix: "composer.\(library.kind.rawValue).\(suffix)",
                                labelPrefix: remove ? "Remove" : nil, dense: true, onToggle: onToggle)
    }

    private func orderedItems(_ order: LoggingItemOrder) -> [TrackingDefinition] {
        let items = section.items
        switch order {
        case .library:
            return items
        case .favourites:
            return items.filter(\.isFavorite) + items.filter { !$0.isFavorite }
        case .recent:
            let recent = usage.ranked(items, byFrequency: false)
            let ids = Set(recent.map(\.id))
            return recent + items.filter { !ids.contains($0.id) }
        }
    }
}
