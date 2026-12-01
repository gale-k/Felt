import SwiftUI

enum DashboardCard: String, CaseIterable, Identifiable {
    case summary, journal, habits
    var id: Self { self }

    var title: String {
        switch self {
        case .summary: "Daily summary"
        case .journal: "Recent journal entries"
        case .habits: "Daily habits"
        }
    }
}

/// Settings store device appearance separately from observed journal history.
struct FeltSettings: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("felt.appearance") private var appearance: FeltAppearance = .system
    @AppStorage("felt.moodStyle") private var moodStyle: MoodIconStyle = .expressive
    @AppStorage("felt.today.summary") private var showSummary = true
    @AppStorage("felt.today.journal") private var showJournal = true
    @AppStorage("felt.today.habits") private var showHabits = true
    @AppStorage("felt.today.order") private var order = "summary,journal,habits"

    var body: some View {
        NavigationStack {
            Form {
                Section("Appearance") {
                    Picker("Appearance", selection: $appearance) {
                        ForEach(FeltAppearance.allCases) { Text($0.name).tag($0) }
                    }
                    Picker("Mood icons", selection: $moodStyle) {
                        ForEach(MoodIconStyle.allCases) { Text($0.name).tag($0) }
                    }
                    NavigationLink {
                        TrackingSelectionSettings(page: .appearance)
                    } label: {
                        Label("Selection Styles", systemImage: "square.grid.2x2")
                    }
                }
                Section("Today") {
                    ForEach(cards) { card in
                        HStack {
                            Toggle(card.title, isOn: visibility(for: card))
                            Spacer()
                            Button { move(card, offset: -1) } label: {
                                Image(systemName: "arrow.up")
                            }
                            .accessibilityLabel("Move \(card.title) up")
                            .disabled(card == cards.first)
                            Button { move(card, offset: 1) } label: {
                                Image(systemName: "arrow.down")
                            }
                            .accessibilityLabel("Move \(card.title) down")
                            .disabled(card == cards.last)
                        }
                        .buttonStyle(.borderless)
                    }
                }
                Section {
                    NavigationLink {
                        TrackingSelectionSettings(page: .logging)
                    } label: {
                        Label("Logging", systemImage: "list.bullet.rectangle")
                    }
                    NavigationLink {
                        DefinitionLibrary()
                    } label: {
                        Label("Tracking library", systemImage: "square.grid.2x2")
                    }
                    NavigationLink {
                        WritingTemplateLibrary()
                    } label: {
                        Label("Writing Templates", systemImage: "doc.on.clipboard")
                    }
                } header: {
                    Text("Tracking")
                } footer: {
                    Text("Life, as it feels.")
                }
                Section("Data") {
                    NavigationLink {
                        FeltCloudSettings()
                    } label: {
                        Label("iCloud Sync", systemImage: "icloud.and.arrow.up")
                    }
                    .accessibilityIdentifier("settings.cloudSync")
                    NavigationLink {
                        FeltBackupSettings()
                    } label: {
                        Label("iCloud Backup", systemImage: "icloud")
                    }
                    .accessibilityIdentifier("settings.backup")
                }
                Section("Privacy") {
                    PrivateAccessButton()
                    #if os(iOS)
                    NavigationLink {
                        SexualActivityHealthView()
                    } label: {
                        Label("Apple Health", systemImage: "heart.text.square")
                    }
                    #endif
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .modifier(PrivateScreenCover())
    }

    static func dashboardOrder(_ raw: String) -> [DashboardCard] {
        var order: [DashboardCard] = []
        for card in raw.split(separator: ",").compactMap({ DashboardCard(rawValue: String($0)) }) + DashboardCard.allCases {
            if !order.contains(card) { order.append(card) }
        }
        return order
    }

    private var cards: [DashboardCard] { Self.dashboardOrder(order) }

    private func visibility(for card: DashboardCard) -> Binding<Bool> {
        switch card {
        case .summary: $showSummary
        case .journal: $showJournal
        case .habits: $showHabits
        }
    }

    private func move(_ card: DashboardCard, offset: Int) {
        var ordered = cards
        guard let source = ordered.firstIndex(of: card), ordered.indices.contains(source + offset) else { return }
        ordered.swapAt(source, source + offset)
        order = ordered.map(\.rawValue).joined(separator: ",")
    }
}
