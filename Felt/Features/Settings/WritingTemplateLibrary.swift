import SwiftData
import SwiftUI

struct WritingTemplateLibrary: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \JournalWritingTemplate.name) private var templates: [JournalWritingTemplate]
    @State private var request: WritingTemplateRequest?
    @State private var removal: JournalWritingTemplate?
    @State private var problem: String?

    var body: some View {
        List {
            Section("Your templates") {
                if templates.isEmpty {
                    Text("Add a template to reuse it in journal entries.").foregroundStyle(.secondary)
                }
                ForEach(templates) { template in
                    Button(template.name) { request = WritingTemplateRequest(template: template) }
                        .contextMenu {
                            Button("Delete Template", systemImage: "trash", role: .destructive) { removal = template }
                        }
                }
            }
            Section("Built-in templates") {
                ForEach(JournalPrompt.allCases) { Text($0.rawValue) }
            }
        }
        .navigationTitle("Writing Templates")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Add Template", systemImage: "plus") { request = WritingTemplateRequest(template: nil) }
            }
        }
        .sheet(item: $request) { WritingTemplateEditor(request: $0) }
        .confirmationDialog("Delete template?", isPresented: Binding(
            get: { removal != nil }, set: { if !$0 { removal = nil } }
        ), presenting: removal) { template in
            Button("Delete Template", role: .destructive) {
                do { try FeltStore.removeWritingTemplate(template, in: context) }
                catch { problem = error.localizedDescription }
            }
        } message: { _ in
            Text("Journal notes that used this template will be kept.")
        }
        .alert("Couldn’t update templates", isPresented: Binding(
            get: { problem != nil }, set: { if !$0 { problem = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: { Text(problem ?? "") }
    }
}

private struct WritingTemplateRequest: Identifiable {
    let id = UUID()
    let template: JournalWritingTemplate?
}

/// Edit a copy so cancelling leaves the saved template intact.
private struct WritingTemplateEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var name: String
    @State private var text: String
    @State private var problem: String?
    let request: WritingTemplateRequest

    init(request: WritingTemplateRequest) {
        self.request = request
        _name = State(initialValue: request.template?.name ?? "")
        _text = State(initialValue: request.template?.text ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Template name", text: $name)
                TextEditor(text: $text)
                    .frame(minHeight: 160)
                    .accessibilityLabel("Template text")
                if let problem { Text(problem).foregroundStyle(.secondary) }
            }
            .formStyle(.grouped)
            .navigationTitle(request.template == nil ? "New Template" : "Edit Template")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do {
                            try FeltStore.saveWritingTemplate(name: name, text: text, editing: request.template, in: context)
                            dismiss()
                        } catch { problem = error.localizedDescription }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                              || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 360)
        #endif
    }
}
