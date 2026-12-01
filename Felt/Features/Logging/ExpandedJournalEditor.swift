import SwiftData
import SwiftUI

enum JournalPrompt: String, CaseIterable, Identifiable {
    case reflection = "Daily reflection"
    case gratitude = "Gratitude"
    case planning = "Plan the next step"
    case idea = "Idea"
    case toDo = "To-do list"
    case brainDump = "Night brain dump"

    var id: Self { self }

    var text: String {
        switch self {
        case .reflection: "What stood out today?\n\nHow did it feel?\n\n"
        case .gratitude: "Something I appreciated today\n\nWhy it mattered\n\n"
        case .planning: "What would help next?\n\nOne small step\n\n"
        case .idea: "The idea\n\nWhat I could try first\n\n"
        case .toDo: "My priority\n\nOther tasks\n- \n\n"
        case .brainDump: "What’s still on my mind?\n\nWhat can wait until tomorrow?\n\n"
        }
    }
}

/// Templates append to the same note in either editor, preserving prior text.
struct JournalTemplateMenu: View {
    @Query(sort: \JournalWritingTemplate.name) private var templates: [JournalWritingTemplate]
    @Binding var note: String

    var body: some View {
        Menu("Templates", systemImage: "doc.on.clipboard") {
            if !templates.isEmpty {
                Section("Your templates") {
                    ForEach(templates) { template in
                        Button(template.name) { append(template.text) }
                    }
                }
            }
            Section("Built-in templates") {
                ForEach(JournalPrompt.allCases) { prompt in
                    Button(prompt.rawValue) { append(prompt.text) }
                }
            }
        }
    }

    private func append(_ text: String) {
        note += (note.isEmpty ? "" : "\n\n") + text
    }
}

/// The expanded editor shares the quick note instead of keeping a second draft.
struct ExpandedJournalEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var note: String

    var body: some View {
        NavigationStack {
            TextEditor(text: $note)
                .padding(12)
                .scrollContentBackground(.hidden)
                .background(FeltTheme.canvas)
                .accessibilityLabel("Journal note")
                .navigationTitle("Journal note")
                .toolbar {
                    ToolbarItem(placement: .secondaryAction) { JournalTemplateMenu(note: $note) }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 460)
        #endif
    }
}
