import SwiftData
import SwiftUI

struct TodayView: View {
    var openComposer: (EntryComposerRequest) -> Void
    var select: (FeltSection) -> Void
    var viewEntry: (UUID) -> Void

    @Environment(\.calendar) private var calendar
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.sensitivePolicy) private var privacy
    @Environment(PrivateJournalAccess.self) private var privateAccess
    @Query(sort: \JournalEntry.occurredAt, order: .reverse) private var entries: [JournalEntry]
    @Query(sort: \TrackingDefinition.sortOrder) private var definitions: [TrackingDefinition]
    @Query private var habits: [Habit]
    @Query private var completions: [HabitCompletion]
    @Query private var habitLogLinks: [HabitLogLink]
    @Query private var habitUntickRules: [HabitLogUntick]
    @Query private var habitContinuations: [HabitLogContinuation]
    @AppStorage("felt.today.summary") private var showSummary = true
    @AppStorage("felt.today.journal") private var showJournal = true
    @AppStorage("felt.today.habits") private var showHabits = true
    @AppStorage("felt.today.order") private var order = "summary,journal,habits"

    private struct Row: Identifiable {
        let entry: JournalEntry
        let preview: EntryPreview
        var id: UUID { preview.content.entryID }
        var content: EntryContent { preview.content }
    }

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            let now = timeline.date
            let rows = entries.map { Row(entry: $0, preview: $0.preview) }
            // Recent entries, streak and memories share the same decoded rows.
            let visible = rows.filter {
                privacy.allows($0.content, on: .journal, unlocked: privateAccess.isUnlocked, readable: $0.preview.isReadable)
            }
            let todaysEntries = visible.filter { calendar.isDate($0.content.occurredAt, inSameDayAs: now) }
            let today = todaysEntries.map(\.content)
            let latest = todaysEntries.first { $0.content.mood != nil }
            FeltPage(spacing: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(now, format: .dateTime.weekday(.wide).day().month(.wide))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(FeltTheme.identity)
                    FeltHeading(title: "today.", subtitle: "One day at a time.")
                }
                .padding(.top, 5)

                checkIn(latest: latest)
                quickActions
                todaysJournal(todaysEntries.filter { $0.id != latest?.id })
                memories(in: rows, on: now)

                ForEach(FeltSettings.dashboardOrder(order)) { card in
                    switch card {
                    case .summary:
                        if showSummary { summary(today, dates: visible.map(\.content.occurredAt), now: now) }
                    case .journal:
                        if showJournal { recentJournal(visible) }
                    case .habits:
                        if showHabits { habitsPreview(now: now) }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func memories(in entries: [Row], on date: Date) -> some View {
        let day = calendar.dateComponents([.month, .day, .year], from: date)
        let matching = entries.filter { entry in
            let previous = calendar.dateComponents([.month, .day, .year], from: entry.content.occurredAt)
            return previous.year != day.year && previous.month == day.month && previous.day == day.day
                && entry.content.occurredAt < date && privacy.allows(entry.content, on: .memory, readable: entry.preview.isReadable)
        }
        if !matching.isEmpty {
            FeltCard {
                FeltSectionTitle(title: "On this day")
                ForEach(matching.prefix(3)) { entry in
                    Button { viewEntry(entry.id) } label: { EntryRow(content: entry.content, showsDay: true) }
                        .buttonStyle(.plain)
                }
            }
        }
    }

    private func checkIn(latest: Row?) -> some View {
        FeltCard(background: FeltTheme.identityWash, padding: 19) {
            VStack(alignment: .leading, spacing: 5) {
                Text("How are you feeling?")
                    .font(.system(.title2, design: .serif, weight: .semibold))
                    .foregroundStyle(FeltTheme.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("Whatever you feel, there’s room for it here.")
                    .font(.subheadline)
                    .foregroundStyle(FeltTheme.mutedInk)
            }
            .padding(.bottom, 3)

            if quickMoods.isEmpty {
                Text("Add a mood in the tracking library to check in.")
                    .font(.subheadline)
                    .foregroundStyle(FeltTheme.mutedInk)
            } else {
                LazyVGrid(columns: moodColumns, spacing: 10) {
                    ForEach(quickMoods) { mood in
                        Button { openComposer(.new(mood: mood)) } label: {
                            VStack(spacing: 7) {
                                MoodGlyph(score: mood.score, colorHex: mood.colorHex, icon: mood.icon, size: 43)
                                Text(mood.name)
                                    .font(.caption.weight(.semibold))
                                    .multilineTextAlignment(.center)
                                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                            }
                            .foregroundStyle(FeltTheme.ink)
                            .frame(maxWidth: .infinity, minHeight: 64)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(mood.name)
                        .accessibilityIdentifier("today.mood.\(mood.score)")
                    }
                }
            }

            if let latest, let mood = latest.content.mood {
                Divider().overlay(FeltTheme.rule)
                HStack(spacing: 9) {
                    HStack(spacing: 6) {
                        Image(systemName: "clock")
                        Text("Latest mood")
                        Spacer(minLength: 3)
                        Text(mood.name).fontWeight(.semibold)
                    }
                    .font(.caption)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Latest mood: \(mood.name)")
                    .accessibilityIdentifier("today.latestMood")
                    editButton(for: latest, latest: true)
                }
                .foregroundStyle(FeltTheme.identity)
            }
        }
    }

    // Keep multiple entries per day. Each edit opens the existing record by ID.
    @ViewBuilder
    private func todaysJournal(_ entries: [Row]) -> some View {
        if !entries.isEmpty {
            FeltCard {
                FeltSectionTitle(title: "Today's entries")
                ForEach(entries) { entry in
                    HStack {
                        Button { viewEntry(entry.id) } label: {
                            EntryRow(content: entry.content)
                        }
                        .buttonStyle(.plain)
                        editButton(for: entry)
                    }
                }
            }
        }
    }

    private func editButton(for entry: Row, latest: Bool = false) -> some View {
        Button {
            openComposer(.edit(entry: entry.entry))
        } label: {
            Label("Edit", systemImage: "pencil")
                .font(.subheadline.weight(.semibold))
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(FeltTheme.identity)
        .disabled(!entry.preview.isReadable)
        .accessibilityLabel(latest ? "Edit latest check-in" : "Edit \(entry.content.displayTitle)")
        .accessibilityIdentifier(latest ? "today.edit.checkIn" : "today.edit.entry")
    }

    private var moodColumns: [GridItem] {
        if typeSize.isAccessibilitySize {
            return [GridItem(.adaptive(minimum: 100), spacing: 8)]
        }
        return Array(repeating: GridItem(.flexible(), spacing: 3), count: max(1, quickMoods.count))
    }

    // Offer one direct action per active category. The full library is available in Log.
    private var quickMoods: [MoodSnapshot] {
        let active = definitions.filter { $0.kind == .mood && !$0.isArchived }
        var ordered: [MoodSnapshot] = []
        for definition in active where !ordered.contains(where: { $0.score == definition.category.score }) {
            let preferred = active.first { $0.category == definition.category && $0.isFavorite } ?? definition
            ordered.append(preferred.moodSnapshot())
        }
        return ordered
    }

    private var quickActions: some View {
        VStack(alignment: .leading, spacing: 9) {
            FeltSectionTitle(title: "A moment for yourself")
            LazyVGrid(columns: actionColumns, spacing: 8) {
                quickAction("Check in", symbol: "face.smiling", intent: .mood)
                    .accessibilityIdentifier("today.log")
                quickAction("Write note", symbol: "square.and.pencil", intent: .note)
                    .accessibilityIdentifier("today.note")
                quickAction("Measure", symbol: "gauge.with.dots.needle.50percent", intent: .measurement)
            }
        }
    }

    private var actionColumns: [GridItem] {
        typeSize.isAccessibilitySize
            ? [GridItem(.adaptive(minimum: 195), spacing: 8)]
            : Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)
    }

    private func quickAction(_ title: String, symbol: String, intent: EntryIntent) -> some View {
        Button { openComposer(.new(intent: intent)) } label: {
            VStack(spacing: 7) {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(FeltTheme.identity)
                Text(title)
                    .font(.caption.weight(.medium))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(FeltTheme.ink)
            }
            .padding(6)
            .frame(maxWidth: .infinity, minHeight: 61)
            .background(FeltTheme.surface, in: .rect(cornerRadius: 15))
            .overlay {
                RoundedRectangle(cornerRadius: 15)
                    .strokeBorder(FeltTheme.rule, lineWidth: 1)
                    .allowsHitTesting(false)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private func summary(_ today: [EntryContent], dates: [Date], now: Date) -> some View {
        let streak = JournalAnalytics.streak(dates, asOf: now, calendar: calendar)
        return FeltCard {
            HStack {
                Label("Today at a glance", systemImage: "sun.max")
                    .font(.headline)
                    .foregroundStyle(FeltTheme.ink)
                Spacer()
                sectionLink("Trace", section: .trace)
            }
            if today.isEmpty {
                Text("Nothing recorded yet.")
                    .font(.subheadline)
                    .foregroundStyle(FeltTheme.mutedInk)
            } else {
                LabeledContent("Entries", value: today.count.formatted())
                if let average = JournalAnalytics.mean(today.compactMap { $0.mood.map { Double($0.score) } }) {
                    LabeledContent("Average mood", value: "\(average.formatted(.number.precision(.fractionLength(0...1)))) / 5")
                }
                summaryLine("Emotions", values: today.flatMap(\.emotions).map(\.name))
                summaryLine("Activities", values: today.flatMap(\.activities).map(\.name))
                summaryLine("Measurements", values: today.flatMap(\.measurements).map { "\($0.name) \($0.formattedValue)" })
            }
            if streak > 0 {
                LabeledContent("Journaling streak", value: streak == 1 ? "1 day" : "\(streak) days")
            }
        }
        .font(.subheadline)
    }

    @ViewBuilder
    private func summaryLine(_ title: String, values: [String]) -> some View {
        if !values.isEmpty {
            let distinct = values.reduce(into: [String]()) { names, item in
                if !names.contains(item) { names.append(item) }
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(title).fontWeight(.medium)
                Text(distinct.joined(separator: " • ")).foregroundStyle(FeltTheme.mutedInk)
            }
        }
    }

    private func recentJournal(_ entries: [Row]) -> some View {
        FeltCard {
            HStack {
                Label("Recent journal entries", systemImage: "book")
                    .font(.headline)
                    .foregroundStyle(FeltTheme.ink)
                Spacer()
                sectionLink("Lately", section: .lately)
            }
            if entries.isEmpty {
                Text("A little space for whatever comes next.")
                    .font(.subheadline)
                    .foregroundStyle(FeltTheme.mutedInk)
            } else {
                ForEach(entries.prefix(3)) { entry in
                    Button { viewEntry(entry.id) } label: {
                        EntryRow(content: entry.content, showsDay: true)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func habitsPreview(now: Date) -> some View {
        let scheduled = habits.filter { $0.isScheduled(on: now, calendar: calendar) }
        // The dashboard only needs today's results, using the same rules as Grow.
        let index = HabitProgressIndex(completions: completions, links: habitLogLinks,
                                       untickIDs: Set(habitUntickRules.map(\.habitID)), continuations: habitContinuations, entries: entries,
                                       privacy: privacy, asOf: now, calendar: calendar, includesHistory: false)
        let complete = scheduled.filter { index.progress(for: $0).isCompleteToday }.count
        return FeltCard {
            HStack {
                Label("Daily goals", systemImage: "leaf")
                    .font(.headline)
                    .foregroundStyle(FeltTheme.ink)
                Spacer()
                sectionLink("Grow", section: .grow)
            }
            Text(scheduled.isEmpty ? "Make room for something you want to do often." : "\(complete) of \(scheduled.count) completed")
                .font(.subheadline)
                .foregroundStyle(FeltTheme.mutedInk)
                .accessibilityIdentifier("today.goalProgress")
        }
    }

    private func sectionLink(_ title: String, section: FeltSection) -> some View {
        Button { select(section) } label: {
            Label(title, systemImage: "arrow.up.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(section.accent)
                .padding(.vertical, 8)
        }
        .buttonStyle(.plain)
    }
}
