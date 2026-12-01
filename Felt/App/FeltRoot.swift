import SwiftData
import SwiftUI

enum FeltSection: String, CaseIterable, Identifiable {
    case today, lately, trace, grow

    var id: Self { self }
    var title: String { rawValue + "." }

    var symbol: String {
        switch self {
        case .today: "sun.horizon"
        case .lately: "book"
        case .trace: "chart.xyaxis.line"
        case .grow: "leaf"
        }
    }

    var accent: Color {
        switch self {
        case .today: FeltTheme.identity
        case .lately: FeltTheme.lately
        case .trace: FeltTheme.trace
        case .grow: FeltTheme.grow
        }
    }
}

private enum FeltSheet: Identifiable {
    case composer(EntryComposerRequest)
    case settings
    case entry(UUID)

    var id: String {
        switch self {
        case .composer(let request): "composer-\(request.id)"
        case .settings: "settings"
        case .entry(let id): "entry-\(id)"
        }
    }
}

struct FeltRoot: View {
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    #endif
    @Environment(\.scenePhase) private var phase
    @Query private var groups: [TrackingGroup]
    @Query private var definitions: [TrackingDefinition]
    @Query private var bindings: [TrackingCatalogueBinding]
    @Query private var memberships: [ActivityGroupMembership]
    @Query private var privacyPreferences: [SensitiveGroupPreference]
    @State private var privateAccess = PrivateJournalAccess()
    @State private var selection: FeltSection = .today
    @State private var sheet: FeltSheet?

    var body: some View {
        let policy = SensitiveJournalPolicy(groups: groups, definitions: definitions, bindings: bindings,
                                            memberships: memberships, preferences: privacyPreferences)
        Group {
            #if os(iOS)
            if sizeClass == .compact {
                compactNavigation
            } else {
                splitNavigation
            }
            #else
            splitNavigation
                .focusedSceneValue(\.activeFeltSheet, $sheet)
            #endif
        }
        .modifier(PrivateScreenCover())
        .sheet(item: $sheet) { destination in
            switch destination {
            case .composer(let request):
                EntryComposer(request: request)
                    #if os(macOS)
                    .frame(minWidth: 650, minHeight: 620)
                    #endif
            case .settings:
                FeltSettings()
                    #if os(macOS)
                    .frame(minWidth: 620, minHeight: 520)
                    #endif
            case .entry(let id):
                EntryDetail(entryID: id)
                #if os(macOS)
                .frame(minWidth: 620, minHeight: 500)
                #endif
            }
        }
        .environment(privateAccess)
        .environment(\.sensitivePolicy, policy)
        .onChange(of: phase) { _, phase in
            if phase == .background { privateAccess.lock() }
        }
    }

    private var compactNavigation: some View {
        VStack(spacing: 0) {
            HStack {
                FeltMark()
                Spacer()
                privateAccessButton
                settingsButton
            }
            .padding(.leading, 22)
            .padding(.trailing, 14)
            .background(FeltTheme.canvas)

            destination
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    compactBar
                }
        }
        .background(FeltTheme.canvas)
    }

    // Log is a modal action. It never changes the selected section.
    private var compactBar: some View {
        HStack(spacing: 5) {
            compactButton(.today)
            compactButton(.lately)
            Button { openComposer(.new()) } label: {
                VStack(spacing: 3) {
                    Image(systemName: "plus")
                        .font(.system(size: 19, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(width: 51, height: 35)
                        .background(FeltTheme.logFill, in: .capsule)
                    Text("log")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(FeltTheme.identity)
                }
                .frame(maxWidth: .infinity, minHeight: 49)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Log")
            .accessibilityIdentifier("navigation.log")
            compactButton(.trace)
            compactButton(.grow)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 7)
        .background(FeltTheme.surface)
        .overlay(alignment: .top) { Rectangle().fill(FeltTheme.rule).frame(height: 1) }
    }

    private func compactButton(_ section: FeltSection) -> some View {
        let isSelected = selection == section
        return Button { selection = section } label: {
            VStack(spacing: 4) {
                Image(systemName: section.symbol)
                    .font(.system(size: 16, weight: .medium))
                    .frame(width: 41, height: 27)
                    .background(isSelected ? section.accent.opacity(0.14) : .clear, in: .capsule)
                Text(section.title).font(.caption.weight(isSelected ? .semibold : .regular))
            }
            .foregroundStyle(isSelected ? section.accent : FeltTheme.mutedInk)
            .frame(maxWidth: .infinity, minHeight: 49)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("navigation.\(section.rawValue)")
    }

    private var splitNavigation: some View {
        NavigationSplitView {
            List(selection: Binding<FeltSection?>(
                get: { selection }, set: { if let value = $0 { selection = value } }
            )) {
                ForEach(FeltSection.allCases) { section in
                    Label(section.title, systemImage: section.symbol)
                        .foregroundStyle(section.accent)
                        .tag(section)
                        .accessibilityIdentifier("navigation.\(section.rawValue)")
                }
            }
            .listStyle(.sidebar)
            .navigationTitle("felt.")
            .safeAreaInset(edge: .bottom) {
                HStack {
                    Button { openComposer(.new()) } label: {
                        Label("log", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("navigation.log")
                    Spacer()
                    privateAccessButton
                    settingsButton
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
            .navigationSplitViewColumnWidth(min: 185, ideal: 215, max: 280)
        } detail: {
            destination
        }
    }

    @ViewBuilder
    private var destination: some View {
        switch selection {
        case .today:
            TodayView(openComposer: openComposer, select: { selection = $0 }, viewEntry: viewEntry)
        case .lately:
            LatelyView(openComposer: openComposer, viewEntry: viewEntry)
        case .trace:
            TraceView(viewEntry: viewEntry)
        case .grow:
            GrowView()
        }
    }

    private var settingsButton: some View {
        Button { sheet = .settings } label: {
            Image(systemName: "gearshape")
                .font(.body.weight(.medium))
                .foregroundStyle(FeltTheme.identity)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Settings")
        .accessibilityIdentifier("navigation.settings")
        .help("Felt Settings")
    }

    private var privateAccessButton: some View {
        PrivateAccessButton()
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .frame(minWidth: 44, minHeight: 44)
    }

    private func openComposer(_ request: EntryComposerRequest) { sheet = .composer(request) }
    private func viewEntry(_ id: UUID) { sheet = .entry(id) }
}

#if os(macOS)
struct FeltCommands: Commands {
    @FocusedValue(\.activeFeltSheet) private var activeSheet

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Entry") { activeSheet?.wrappedValue = .composer(.new()) }
                .keyboardShortcut("n")
                .disabled(activeSheet == nil)
        }
        CommandGroup(after: .appInfo) {
            Button("Felt Settings…") { activeSheet?.wrappedValue = .settings }
                .keyboardShortcut(",")
                .disabled(activeSheet == nil)
        }
    }
}

private extension FocusedValues {
    @Entry var activeFeltSheet: Binding<FeltSheet?>?
}
#endif
