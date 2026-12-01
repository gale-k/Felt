import SwiftData
import SwiftUI

private enum JournalGrouping: String, CaseIterable, Identifiable {
    case day, week, month, year

    var id: Self { self }
    var label: String { rawValue.capitalized }

    var component: Calendar.Component {
        switch self {
        case .day: .day
        case .week: .weekOfYear
        case .month: .month
        case .year: .year
        }
    }

    func heading(for date: Date) -> String {
        switch self {
        case .day: date.formatted(.dateTime.weekday(.wide).day().month(.wide).year())
        case .week: "Week of \(date.formatted(.dateTime.day().month(.abbreviated).year()))"
        case .month: date.formatted(.dateTime.month(.wide).year())
        case .year: date.formatted(.dateTime.year())
        }
    }
}

struct LatelyView: View {
    var openComposer: (EntryComposerRequest) -> Void
    var viewEntry: (UUID) -> Void

    @Environment(\.calendar) private var calendar
    @Environment(\.sensitivePolicy) private var privacy
    @Environment(PrivateJournalAccess.self) private var privateAccess
    @Query(sort: \JournalEntry.occurredAt, order: .reverse) private var entries: [JournalEntry]
    @Query private var groups: [TrackingGroup]
    @Query private var memberships: [ActivityGroupMembership]
    @Query private var bindings: [TrackingCatalogueBinding]
    @State private var search = ""
    @State private var favoriteOnly = false
    @State private var mood: MoodCategory?
    @State private var limitToDay = false
    @State private var day = Date.now
    @State private var showsCalendar = false
    @State private var exportsJournal = false
    @State private var exportDocument: JournalCSVDocument?
    @State private var exportError: String?
    @AppStorage("felt.lately.grouping") private var grouping: JournalGrouping = .day
    @AppStorage("felt.lately.oldestFirst") private var oldestFirst = false

    var body: some View {
        let visible = visibleEntries
        let shown = filtered(visible)
        let hasVisibleEntries = !visible.isEmpty
        let pinned = shown.filter(\.isPinned)
        let grouped = Dictionary(grouping: shown.filter { !$0.isPinned }) {
            calendar.dateInterval(of: grouping.component, for: $0.occurredAt)?.start ?? calendar.startOfDay(for: $0.occurredAt)
        }
        let groupedDates = grouped.keys.sorted(by: oldestFirst ? (<) : (>))
        FeltPage {
            FeltHeading(title: "lately.", subtitle: "Life, as it has been.", accent: FeltTheme.lately)
            searchAndFilters(count: shown.count)
            if showsCalendar {
                DatePicker("Journal calendar", selection: $day, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .accessibilityIdentifier("journal.calendar")
            }

            if shown.isEmpty {
                // The empty state uses the same visibility rules as the list.
                FeltEmpty(title: hasVisibleEntries ? "No matching entries" : "Your journal is yours to fill.",
                          description: hasVisibleEntries ? "Try a different search or change your filters." : "Your notes, check-ins and records will appear here.",
                          symbol: hasVisibleEntries ? "magnifyingglass" : "book.closed", accent: FeltTheme.lately)
                if !hasVisibleEntries {
                    Button { openComposer(.new(intent: .note, date: limitToDay ? day : .now)) } label: {
                        Label("Write a note", systemImage: "square.and.pencil")
                    }
                    .buttonStyle(.bordered)
                    .tint(FeltTheme.lately)
                }
            } else {
                if !pinned.isEmpty {
                    entryGroup(title: "Pinned", entries: pinned)
                }
                ForEach(groupedDates, id: \.self) { date in
                    entryGroup(title: grouping.heading(for: date), entries: grouped[date, default: []])
                }
            }
        }
        .fileExporter(isPresented: $exportsJournal, document: exportDocument,
                      contentType: .commaSeparatedText, defaultFilename: "Felt Journal") { result in
            if case .failure(let error) = result { exportError = error.localizedDescription }
            exportDocument = nil
        }
        .alert("Couldn’t export the journal", isPresented: Binding(
            get: { exportError != nil }, set: { if !$0 { exportError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: { Text(exportError ?? "") }
    }

    private func searchAndFilters(count: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(FeltTheme.lately)
                TextField("Search journal", text: $search)
                    .textFieldStyle(.plain)
                    .accessibilityIdentifier("journal.search")
                if !search.isEmpty {
                    Button { search = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Clear search")
                }
            }
            .padding(12)
            .background(FeltTheme.surface, in: .rect(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12).strokeBorder(FeltTheme.rule, lineWidth: 1)
                    .allowsHitTesting(false)
            }

            HStack {
                Button(showsCalendar ? "Close calendar" : "Calendar", systemImage: "calendar") {
                    showsCalendar.toggle()
                    limitToDay = showsCalendar
                }
                .labelStyle(.iconOnly)
                .accessibilityIdentifier("journal.showCalendar")
                Menu {
                    Toggle("Favourites only", isOn: $favoriteOnly)
                    Toggle("One day", isOn: $limitToDay)
                    Picker("Mood category", selection: $mood) {
                        Text("Any Mood").tag(nil as MoodCategory?)
                        ForEach(MoodCategory.allCases.reversed()) { category in
                            Text(category.name).tag(Optional(category))
                        }
                    }
                    Picker("Group by", selection: $grouping) {
                        ForEach(JournalGrouping.allCases) { Text($0.label).tag($0) }
                    }
                    Toggle("Oldest first", isOn: $oldestFirst)
                    Button("Export journal as CSV", systemImage: "square.and.arrow.up", action: export)
                } label: {
                    Label("Filters", systemImage: "line.3.horizontal.decrease")
                }
                .tint(FeltTheme.lately)

                if favoriteOnly || limitToDay || mood != nil {
                    Button("Clear filters") {
                        favoriteOnly = false
                        limitToDay = false
                        showsCalendar = false
                        mood = nil
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(FeltTheme.lately)
                }
                Spacer()
                Text("\(count) entries")
                    .foregroundStyle(FeltTheme.mutedInk)
            }
            .font(.subheadline)
            if limitToDay {
                HStack {
                    DatePicker("Showing", selection: $day, displayedComponents: .date)
                        .fixedSize()
                    Spacer()
                    Button { openComposer(.new(date: day)) } label: {
                        Image(systemName: "plus.circle").font(.title3)
                    }
                    .accessibilityLabel("Log an entry for this day")
                }
            }
        }
    }

    private var visibleEntries: [EntryContent] {
        // Only metadata is needed for search and rows. Exports still read the full entry.
        entries.compactMap { entry in
            let preview = entry.preview
            return privacy.allows(preview.content, on: limitToDay ? .calendar : .journal,
                                  unlocked: privateAccess.isUnlocked, readable: preview.isReadable) ? preview.content : nil
        }
    }

    private func export() {
        let permitted = entries.compactMap { entry -> EntryContent? in
            let content = entry.content
            return privacy.allows(content, on: .export, readable: entry.historyIsReadable) ? content : nil
        }
        exportDocument = JournalCSVDocument(entries: permitted)
        exportsJournal = true
    }

    private func filtered(_ visible: [EntryContent]) -> [EntryContent] {
        let term = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let aliases = term.isEmpty ? [:] : Dictionary(grouping: bindings, by: \.targetID).mapValues {
            $0.flatMap { StarterTrackingCatalogue.itemsByKey[$0.key]?.names ?? [] }
        }
        let groupNames = Dictionary(groups.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        let placements = term.isEmpty ? [:] : Dictionary(grouping: memberships, by: \.definitionID).mapValues {
            $0.compactMap { groupNames[$0.groupID] }
        }
        let result = visible.lazy.filter { entry in
            (!favoriteOnly || entry.isFavorite)
            && (!limitToDay || calendar.isDate(entry.occurredAt, inSameDayAs: day))
        }
        .filter { entry in
            guard mood == nil || entry.mood?.category == mood else { return false }
            if term.isEmpty { return true }
            let prose = [entry.title, entry.note, entry.mood?.name ?? ""] + entry.tags
            let activityTerms = entry.activities.flatMap { activity in
                [activity.name, activity.group] + aliases[activity.id, default: []] + placements[activity.id, default: []]
            }
            let details = entry.emotions.map(\.name) + activityTerms + entry.measurements.map(\.name)
            return (prose + details).contains { $0.localizedStandardContains(term) }
        }
        .sorted {
            if $0.occurredAt == $1.occurredAt { return $0.entryID.uuidString < $1.entryID.uuidString }
            return oldestFirst ? $0.occurredAt < $1.occurredAt : $0.occurredAt > $1.occurredAt
        }
        return result
    }

    private func entryGroup(title: String, entries: [EntryContent]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(FeltTheme.lately)
                .accessibilityAddTraits(.isHeader)
            FeltCard {
                ForEach(entries, id: \.entryID) { entry in
                    if entry.entryID != entries.first?.entryID { Divider().overlay(FeltTheme.rule) }
                    Button { viewEntry(entry.entryID) } label: {
                        EntryRow(content: entry, showsDay: grouping != .day || entry.isPinned)
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("journal.entry")
                    .contextMenu {
                        Button("Open Entry") { viewEntry(entry.entryID) }
                    }
                }
            }
        }
    }
}

/// Entry summaries are shared by the timeline, Today and chart inspection.
struct EntryRow: View {
    let content: EntryContent
    var showsDay = false

    var body: some View {
        HStack(alignment: .top, spacing: 11) {
            if let mood = content.mood {
                MoodGlyph(score: mood.score, colorHex: mood.colorHex, icon: mood.icon, size: 36)
            } else {
                Image(systemName: "text.alignleft")
                    .foregroundStyle(FeltTheme.lately)
                    .frame(width: 36, height: 36)
                    .background(FeltTheme.latelyWash, in: .circle)
                    .accessibilityHidden(true)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(content.displayTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(FeltTheme.ink)
                    .lineLimit(2)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(FeltTheme.mutedInk)
                    .lineLimit(2)
            }
            Spacer(minLength: 4)
            if content.isFavorite {
                Image(systemName: "star.fill").font(.caption2)
                    .foregroundStyle(FeltTheme.grow)
                    .accessibilityLabel("Favourite")
            }
            Image(systemName: "chevron.right")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(FeltTheme.lately)
                .accessibilityHidden(true)
        }
        .frame(minHeight: 44)
        .multilineTextAlignment(.leading)
        .contentShape(.rect)
    }

    private var subtitle: String {
        let date = showsDay
            ? content.occurredAt.formatted(.dateTime.day().month(.abbreviated).hour().minute())
            : content.occurredAt.formatted(.dateTime.hour().minute())
        let details = [
            content.mood?.name,
            content.activities.first?.name,
            content.measurements.first.map { "\($0.name) \($0.formattedValue)" }
        ].compactMap { $0 }.filter { $0 != content.displayTitle }
        return ([date] + details).joined(separator: " • ")
    }
}

extension EntryContent {
    var displayTitle: String {
        let firstLine = note.split(whereSeparator: \.isNewline).first.map(String.init)
        if !title.isEmpty { return title }
        return firstLine ?? mood?.name ?? measurements.first?.name ?? activities.first?.name ?? emotions.first?.name ?? "Journal entry"
    }
}
