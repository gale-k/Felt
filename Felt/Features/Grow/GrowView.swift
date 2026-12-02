import SwiftData
import SwiftUI

struct GrowView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.calendar) private var calendar
    @Environment(\.sensitivePolicy) private var privacy
    @Query(sort: \Habit.createdAt) private var habits: [Habit]
    @Query private var completions: [HabitCompletion]
    @Query private var logLinks: [HabitLogLink]
    @Query private var untickRules: [HabitLogUntick]
    @Query private var continuations: [HabitLogContinuation]
    @Query private var entries: [JournalEntry]
    @State private var editor: GoalEditorRequest?
    @State private var failure: String?
    @State private var showingArchived = false

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            let today = timeline.date
            let scheduled = habits.filter { $0.isScheduled(on: today, calendar: calendar) }
            let index = HabitProgressIndex(completions: completions, links: logLinks, untickIDs: Set(untickRules.map(\.habitID)),
                                           continuations: continuations, entries: entries,
                                           privacy: privacy, asOf: today, calendar: calendar)
            let progress = scheduled.map { index.progress(for: $0) }
            let checked = progress.filter(\.isCompleteToday).count
            FeltPage {
                FeltHeading(title: "grow.", subtitle: "Small things add up.", accent: FeltTheme.grow)
                if scheduled.isEmpty {
                    FeltEmpty(title: "What would you like to make time for?",
                              description: "Set a daily goal and build a streak by checking it off or linking it to your log.",
                              symbol: "leaf", accent: FeltTheme.grow)
                } else {
                    FeltCard(background: FeltTheme.growWash) {
                        FeltSectionTitle(title: "Today’s goals")
                        Text("\(checked) of \(scheduled.count) completed")
                            .font(.subheadline)
                            .foregroundStyle(FeltTheme.grow)
                        ProgressView(value: Double(checked), total: Double(scheduled.count))
                            .tint(FeltTheme.grow)
                            .accessibilityHidden(true)
                    }
                    FeltCard {
                        ForEach(Array(zip(scheduled, progress)), id: \.0.id) { habit, progress in
                            if habit.id != scheduled.first?.id { Divider().overlay(FeltTheme.rule) }
                            habitRow(habit, progress: progress, today: today)
                        }
                    }
                }

                HStack {
                    Button {
                        editor = GoalEditorRequest()
                    } label: {
                        Label("New goal", systemImage: "plus")
                    }
                    .accessibilityIdentifier("grow.newGoal")
                    .buttonStyle(.bordered)
                    .tint(FeltTheme.grow)
                    if !availableSuggestions.isEmpty {
                        Menu("Suggestions", systemImage: "sparkles") {
                            ForEach(availableSuggestions) { suggestion in
                                Button(suggestion.name, systemImage: suggestion.symbol) {
                                    editor = GoalEditorRequest(suggestion: suggestion)
                                }
                            }
                        }
                        .tint(FeltTheme.grow)
                    }
                    Spacer()
                    if habits.contains(where: \.isArchived) {
                        Toggle("Show archived", isOn: $showingArchived)
                            .font(.subheadline)
                    }
                }

                if showingArchived {
                    ForEach(habits.filter(\.isArchived)) { habit in
                        FeltCard {
                            LabeledContent(habit.name) {
                                Button("Restore") { archive(false, habit: habit) }
                                    .foregroundStyle(FeltTheme.grow)
                            }
                        }
                    }
                }
            }
        }
        .sheet(item: $editor) { request in
            GoalEditor(request: request)
                #if os(macOS)
                .frame(minWidth: 490, minHeight: 400)
                #endif
        }
        .alert("Felt couldn’t save the change", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK", role: .cancel) { failure = nil }
        } message: {
            Text(failure ?? "")
        }
    }

    private func habitRow(_ habit: Habit, progress: HabitProgress, today: Date) -> some View {
        let done = progress.isCompleteToday
        let logStatus: String? = if progress.blockedToday { "Incomplete from log" }
        else if progress.loggedToday { "Completed from log" }
        else { nil }
        let linkDetail = progress.unticksWhenLogged ? "Unticks if logged" : progress.hasLogLink ? "Linked to log" : nil
        return HStack {
            VStack(alignment: .leading, spacing: 4) {
                Group {
                    if let logStatus {
                        // A saved log determines the day's status whenever the rule matches.
                        completionLabel(habit.name, done: done, detail: logStatus)
                            .accessibilityElement(children: .ignore)
                    } else {
                        Button {
                            perform { try FeltStore.toggleCompletion(for: habit, on: today, in: context, calendar: calendar) }
                        } label: {
                            completionLabel(habit.name, done: done, detail: linkDetail)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .accessibilityLabel(habit.name)
                .accessibilityValue(logStatus ?? (done ? "Completed" : "Outstanding"))
                .accessibilityIdentifier("grow.goal")

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 14) { streakLabels(progress) }
                    VStack(alignment: .leading, spacing: 4) { streakLabels(progress) }
                }
                .font(.caption)
                .foregroundStyle(FeltTheme.mutedInk)
                .padding(.leading, 30)
                .padding(.bottom, 6)
            }
            Menu {
                Button("Edit goal", systemImage: "pencil") {
                    let link = logLinks.first { $0.habitID == habit.id }
                    editor = GoalEditorRequest(habit: habit, rule: link?.rule(unticksWhenLogged: progress.unticksWhenLogged),
                                               continuations: continuations.filter { $0.habitID == habit.id }.map(\.replacement))
                }
                Button("Archive", systemImage: "archivebox") { archive(true, habit: habit) }
            } label: {
                Image(systemName: "ellipsis.circle").frame(minWidth: 44, minHeight: 44)
            }
            .menuStyle(.borderlessButton)
            .foregroundStyle(FeltTheme.grow)
            .accessibilityLabel("Manage \(habit.name)")
        }
    }

    private func completionLabel(_ name: String, done: Bool, detail: String?) -> some View {
        HStack(spacing: 10) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(FeltTheme.grow)
            VStack(alignment: .leading, spacing: 2) {
                Text(name).foregroundStyle(FeltTheme.ink)
                if let detail {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(FeltTheme.mutedInk)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: 44)
        .contentShape(.rect)
    }

    @ViewBuilder
    private func streakLabels(_ progress: HabitProgress) -> some View {
        Label {
            Text("Current: \(progress.currentStreak) \(progress.currentStreak == 1 ? "day" : "days")")
        } icon: {
            Image(systemName: "flame")
                .foregroundStyle(FeltTheme.grow)
        }
        .accessibilityIdentifier("grow.currentStreak")
        Text("Best: \(progress.bestStreak) \(progress.bestStreak == 1 ? "day" : "days")")
            .accessibilityIdentifier("grow.bestStreak")
    }

    private var availableSuggestions: [HabitSuggestion] {
        let existing = Set(habits.map { StarterTrackingCatalogue.normalize($0.name) })
        return HabitSuggestion.starters.filter { !existing.contains(StarterTrackingCatalogue.normalize($0.name)) }
    }

    private func archive(_ archived: Bool, habit: Habit) {
        perform { try FeltStore.setArchived(archived, for: habit, in: context) }
    }

    private func perform(_ changes: () throws -> Void) {
        // Store operations commit or roll back before the view reflects the new state.
        do { try changes() } catch { failure = error.localizedDescription }
    }
}

/// Suggestions prefill new daily goals without changing existing history.
struct HabitSuggestion: Identifiable {
    let name: String
    let symbol: String
    var id: String { name }

    static let starters = [
        Self(name: "Short exercise", symbol: "figure.walk"),
        Self(name: "Sleep 8 hours", symbol: "bed.double.fill"),
        Self(name: "Drink water", symbol: "drop.fill"),
        Self(name: "No sweets", symbol: "hand.raised.fill"),
        Self(name: "No smoking", symbol: "slash.circle"),
        Self(name: "Go to bed early", symbol: "moon.stars.fill"),
        Self(name: "Make time together", symbol: "heart.circle.fill"),
        Self(name: "Write in my journal", symbol: "pencil.and.outline")
    ]
}
