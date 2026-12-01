import SwiftData
import SwiftUI

struct GrowView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.calendar) private var calendar
    @Query(sort: \Habit.createdAt) private var habits: [Habit]
    @Query private var completions: [HabitCompletion]
    @State private var showingHabitEditor = false
    @State private var name = ""
    @State private var symbol = "leaf"
    @State private var failure: String?
    @State private var showingArchived = false

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            let today = timeline.date
            let scheduled = habits.filter { $0.isScheduled(on: today, calendar: calendar) }
            let checked = scheduled.filter { isDone($0, today: today) }.count
            FeltPage {
                FeltHeading(title: "grow.", subtitle: "Small things add up.", accent: FeltTheme.grow)
                if scheduled.isEmpty {
                    FeltEmpty(title: "What would you like to make time for?",
                              description: "Choose a daily habit and check it off when it happens.",
                              symbol: "leaf", accent: FeltTheme.grow)
                } else {
                    FeltCard(background: FeltTheme.growWash) {
                        FeltSectionTitle(title: "Today’s habits")
                        Text("\(checked) of \(scheduled.count) completed")
                            .font(.subheadline)
                            .foregroundStyle(FeltTheme.grow)
                        ProgressView(value: Double(checked), total: Double(scheduled.count))
                            .tint(FeltTheme.grow)
                            .accessibilityHidden(true)
                    }
                    FeltCard {
                        ForEach(scheduled) { habit in
                            if habit.id != scheduled.first?.id { Divider().overlay(FeltTheme.rule) }
                            habitRow(habit, today: today)
                        }
                    }
                }

                HStack {
                    Button {
                        openHabitEditor()
                    } label: {
                        Label("New habit", systemImage: "plus")
                    }
                    .buttonStyle(.bordered)
                    .tint(FeltTheme.grow)
                    if !availableSuggestions.isEmpty {
                        Menu("Suggestions", systemImage: "sparkles") {
                            ForEach(availableSuggestions) { suggestion in
                                Button(suggestion.name, systemImage: suggestion.symbol) { openHabitEditor(suggestion) }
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
        .alert("New daily habit", isPresented: $showingHabitEditor) {
            TextField("Habit name", text: $name)
            Button("Cancel", role: .cancel) {}
            Button("Add", action: insertHabit)
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .alert("Felt couldn’t save the change", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK", role: .cancel) { failure = nil }
        } message: {
            Text(failure ?? "")
        }
    }

    private func habitRow(_ habit: Habit, today: Date) -> some View {
        let done = isDone(habit, today: today)
        return HStack {
            Button {
                perform { try FeltStore.toggleCompletion(for: habit, on: today, in: context, calendar: calendar) }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: done ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(FeltTheme.grow)
                    Text(habit.name).foregroundStyle(FeltTheme.ink)
                    Spacer()
                }
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(habit.name)
            .accessibilityValue(done ? "Completed" : "Outstanding")
            Menu {
                Button("Archive", systemImage: "archivebox") { archive(true, habit: habit) }
            } label: {
                Image(systemName: "ellipsis.circle").frame(minWidth: 44, minHeight: 44)
            }
            .menuStyle(.borderlessButton)
            .foregroundStyle(FeltTheme.grow)
            .accessibilityLabel("Manage \(habit.name)")
        }
    }

    private func isDone(_ habit: Habit, today: Date) -> Bool {
        habit.isComplete(on: today, completions: completions, calendar: calendar)
    }

    private func insertHabit() {
        perform { try FeltStore.insert(Habit(name: name, symbol: symbol), in: context) }
    }

    private var availableSuggestions: [HabitSuggestion] {
        let existing = Set(habits.map { StarterTrackingCatalogue.normalize($0.name) })
        return HabitSuggestion.starters.filter { !existing.contains(StarterTrackingCatalogue.normalize($0.name)) }
    }

    private func openHabitEditor(_ suggestion: HabitSuggestion? = nil) {
        name = suggestion?.name ?? ""
        symbol = suggestion?.symbol ?? "leaf"
        showingHabitEditor = true
    }

    private func archive(_ archived: Bool, habit: Habit) {
        perform { try FeltStore.setArchived(archived, for: habit, in: context) }
    }

    private func perform(_ changes: () throws -> Void) {
        // Store operations commit or roll back before the view reflects the new state.
        do { try changes() } catch { failure = error.localizedDescription }
    }
}

/// Suggestions prefill the ordinary daily habit editor. Choosing a suggestion
/// leaves existing habits and their completion history alone.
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
