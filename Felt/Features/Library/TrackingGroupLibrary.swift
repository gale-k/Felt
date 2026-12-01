import SwiftData
import SwiftUI

/// A group's archive state controls discovery without changing or archiving
/// each member. Restoring the group brings its available members back.
struct TrackingGroupLibrary: View {
    @Environment(\.modelContext) private var context
    @Environment(\.sensitivePolicy) private var privacy
    @Environment(PrivateJournalAccess.self) private var privateAccess
    @Query(sort: \TrackingGroup.sortOrder) private var groups: [TrackingGroup]
    @State private var editor: GroupEditorRequest?
    @State private var showsCatalogue = false
    @State private var problem: String?
    let kind: TrackingKind

    private var items: [TrackingGroup] { groups.filter { $0.kind == kind } }
    private var visibleItems: [TrackingGroup] {
        items.filter { privateAccess.isUnlocked || !privacy.isSensitive(groupID: $0.id) }
    }
    private var available: [TrackingGroup] { visibleItems.filter { !$0.isArchived } }

    var body: some View {
        List {
            if kind == .activity { PrivateAccessButton() }
            Section("Available groups") {
                ForEach(available, content: row)
                    .onMove(perform: reorder)
            }
            let archived = visibleItems.filter(\.isArchived)
            if !archived.isEmpty {
                Section("Archived groups") { ForEach(archived, content: row) }
            }
        }
        .navigationTitle("\(kind.selectionTitle) groups")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if kind == .activity {
                    Menu("Add Group", systemImage: "plus") {
                        Button("Browse suggested groups", systemImage: "folder") { showsCatalogue = true }
                        Button("Create custom group", systemImage: "plus", action: addCustomGroup)
                    }
                } else {
                    Button("Add Group", systemImage: "plus", action: addCustomGroup)
                }
            }
            #if os(iOS)
            if available.count > 1 {
                ToolbarItem(placement: .secondaryAction) { EditButton() }
            }
            #endif
        }
        .sheet(item: $editor) { request in
            TrackingGroupEditor(kind: kind, request: request)
                .modifier(PrivateScreenCover())
        }
        .sheet(isPresented: $showsCatalogue) { StarterGroupCatalogue() }
        .onChange(of: privateAccess.isUnlocked) { _, unlocked in
            if !unlocked, let group = editor?.group, privacy.isSensitive(groupID: group.id) { editor = nil }
        }
        .alert("Couldn’t update the order", isPresented: Binding(
            get: { problem != nil }, set: { if !$0 { problem = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(problem ?? "")
        }
    }

    private func addCustomGroup() {
        editor = GroupEditorRequest(content: .init(sortOrder: (items.last?.sortOrder ?? -1) + 1))
    }

    private func row(_ group: TrackingGroup) -> some View {
        Button {
            editor = GroupEditorRequest(content: group.content, group: group)
        } label: {
            HStack(spacing: 12) {
                TrackingIcon(value: group.icon, fallback: kind.selectionSymbol)
                    .frame(width: 22, height: 22)
                    .foregroundStyle(FeltTheme.identity)
                    .padding(5)
                    .background(FeltTheme.color(group.colorHex).opacity(0.25), in: .rect(cornerRadius: 8))
                Text(group.name)
                Spacer()
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            if let index = available.firstIndex(where: { $0.id == group.id }) {
                if index > 0 {
                    Button("Move Up", systemImage: "arrow.up") { reorder(IndexSet(integer: index), index - 1) }
                }
                if index + 1 < available.count {
                    Button("Move Down", systemImage: "arrow.down") { reorder(IndexSet(integer: index), index + 2) }
                }
            }
        }
    }

    private func reorder(_ positions: IndexSet, _ destination: Int) {
        var active = available
        active.move(fromOffsets: positions, toOffset: destination)
        var next = active.makeIterator()
        // Archived and locked groups keep their positions among editable rows.
        let reorderedIDs = Set(active.map(\.id))
        let ordered = items.map { reorderedIDs.contains($0.id) ? (next.next() ?? $0) : $0 }
        do {
            try FeltStore.reorderGroups(ordered, in: context)
        } catch {
            problem = error.localizedDescription
        }
    }
}

private struct GroupEditorRequest: Identifiable {
    let id = UUID()
    let content: TrackingGroupContent
    var group: TrackingGroup?
}

private struct TrackingGroupEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.sensitivePolicy) private var privacy
    @Environment(PrivateJournalAccess.self) private var privateAccess
    @State private var content: TrackingGroupContent
    @State private var problem: String?
    let kind: TrackingKind
    let request: GroupEditorRequest

    init(kind: TrackingKind, request: GroupEditorRequest) {
        self.kind = kind
        self.request = request
        _content = State(initialValue: request.content)
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Group name", text: $content.name)
                TrackingIconField(icon: $content.icon, fallback: kind.selectionSymbol)
                TrackingColourField(colour: $content.colorHex)
                if let group = request.group {
                    Section("Quick logging") {
                        LoggingGroupSettings(groupID: group.id.uuidString)
                    }
                    if kind == .activity {
                        Section {
                            if privateAccess.isUnlocked {
                                Toggle("Sensitive group", isOn: sensitiveBinding(group.id))
                                if privacy.isSensitive(groupID: group.id) {
                                    Toggle("Conceal in logging", isOn: concealedBinding(group.id))
                                }
                            } else {
                                PrivateAccessButton()
                            }
                        } header: {
                            Text("Privacy")
                        } footer: {
                            Text("Sensitive entries stay in the private journal and statistics. Felt leaves them out of previews, memories, reports and exports.")
                        }
                    }
                    Section {
                        Toggle("Archived", isOn: $content.isArchived)
                    } footer: {
                        Text("Archived groups are hidden when logging. Previously recorded entries keep their observations.")
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(request.group == nil ? "Add group" : "Edit group")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(content.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .alert("Couldn’t save group", isPresented: Binding(
                get: { problem != nil }, set: { if !$0 { problem = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(problem ?? "")
            }
        }
        #if os(macOS)
        .frame(minWidth: 440, minHeight: 340)
        #endif
    }

    private func sensitiveBinding(_ id: UUID) -> Binding<Bool> {
        Binding(get: { privacy.isSensitive(groupID: id) }, set: {
            updatePrivacy(id, sensitive: $0, concealed: privacy.conceals(groupID: id))
        })
    }

    private func concealedBinding(_ id: UUID) -> Binding<Bool> {
        Binding(get: { privacy.conceals(groupID: id) }, set: { updatePrivacy(id, sensitive: true, concealed: $0) })
    }

    private func updatePrivacy(_ id: UUID, sensitive: Bool, concealed: Bool) {
        guard privateAccess.isUnlocked else { return }
        do { try FeltStore.updateGroupPrivacy(id, sensitive: sensitive, concealed: concealed, in: context) }
        catch { problem = error.localizedDescription }
    }

    private func save() {
        guard let colour = TrackingColourField.normalised(content.colorHex) else {
            problem = "Enter a six-digit colour such as #A18AB6, or leave the colour empty."
            return
        }
        do {
            var revised = content
            revised.colorHex = colour
            try FeltStore.saveGroup(revised, kind: kind, editing: request.group, in: context)
            dismiss()
        } catch {
            problem = error.localizedDescription
        }
    }
}
