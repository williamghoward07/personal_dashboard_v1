import SwiftUI
import StudyKit

/// Everything about one todo. Edits save as you leave each field.
struct TodoDetail: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let id: String
    @State private var title = ""
    @State private var notes = ""
    @State private var newStep = ""
    @State private var choosingDate = false
    @FocusState private var focus: Field?
    private enum Field { case title, notes, step }

    var body: some View {
        let store = model.store
        if let todo = store.row(Todo.self, id) {
            List {
                Section {
                    HStack(spacing: 0) {
                        Tick("Finished", done: todo.completedAt != nil) { model.finish(todo) }
                        TextField("Title", text: $title, axis: .vertical).font(.title3.weight(.semibold)).focused($focus, equals: .title)
                    }
                    TextField("Notes", text: $notes, axis: .vertical).lineLimit(2...12).focused($focus, equals: .notes)
                }
                Section {
                    Button { choosingDate = true } label: { LabeledContent("Due", value: TodoLogic.formatDue(todo, todayKey: LondonDay.key())?.label ?? "No date") }
                    Toggle("Starred", isOn: Binding { todo.starred } set: { store.setTodoStarred(id, $0) })
                    Picker("List", selection: Binding { todo.listId } set: { store.editTodo(id, [.listId: JSONValue($0)]) }) {
                        Text("None").tag(String?.none)
                        ForEach(store.rows(TodoList.self).sorted { $0.sortOrder < $1.sortOrder }) { Text($0.name).tag(String?.some($0.id)) }
                    }
                    Picker("Workspace", selection: Binding { todo.workspaceId } set: { store.editTodo(id, [.workspaceId: JSONValue($0)]) }) {
                        Text("None").tag(String?.none)
                        ForEach(store.rows(Workspace.self).filter { $0.archivedAt == nil || $0.id == todo.workspaceId }.sorted { $0.title < $1.title }) { Text($0.title).tag(String?.some($0.id)) }
                    }
                }
                if todo.parentId == nil {
                    Section("Steps") {
                        ForEach(store.rows(Todo.self).filter { $0.parentId == id }.sorted { $0.createdAt < $1.createdAt }) { step in
                            HStack(spacing: 0) { Tick("Finish \(step.title)", done: step.completedAt != nil) { store.setTodoDone(step.id, step.completedAt == nil) }; RowText(step.title, nil, struck: step.completedAt != nil) }
                                .swipeActions { Button("Delete", systemImage: "trash", role: .destructive) { store.deleteWithUndo(step, model) }.tint(Theme.danger) }
                        }
                        TextField("Add a step", text: $newStep).focused($focus, equals: .step).submitLabel(.next)
                            .onSubmit { store.addTodo(newStep, parentId: id); newStep = ""; focus = .step }
                    }
                }
                if todo.mstodoTaskId != nil { Text("Also in Microsoft To Do.").font(.footnote).foregroundStyle(Theme.secondary).listRowBackground(Color.clear) }
                Button("Delete todo", role: .destructive) { store.deleteWithUndo(todo, model); dismiss() }
            }
            .studyList()
            .navigationTitle("Todo").navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $choosingDate) {
                DueEditor(date: Binding { store.row(Todo.self, id)?.dueDate } set: { store.editTodo(id, [.dueDate: JSONValue($0)]) },
                          time: Binding { store.row(Todo.self, id)?.dueTime } set: { store.editTodo(id, [.dueTime: JSONValue($0)]) })
            }
            .onAppear { title = todo.title; notes = todo.notes ?? "" }
            // A change from elsewhere shows here unless that field is being edited.
            .onChange(of: todo.title) { old, new in if title == old { title = new } }
            .onChange(of: todo.notes) { old, new in if notes == (old ?? "") { notes = new ?? "" } }
            .onChange(of: focus) { save() }.onDisappear(perform: save)
        } else { EmptyNote("This todo has gone", "checkmark.circle", "It may have been deleted on another device.") }
    }

    private func save() {
        guard model.store.row(Todo.self, id) != nil else { return }
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines), notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        var fields: [Todo.CodingKeys: JSONValue] = [.notes: notes.isEmpty ? .null : .string(notes)]
        if !title.isEmpty { fields[.title] = .string(title) }
        model.store.editTodo(id, fields)
    }
}

extension StudyStore {
    /// Deletes with an undo that puts the todo and its steps back.
    func deleteWithUndo(_ todo: Todo, _ model: AppModel) {
        let gone = deleteTodo(todo.id)
        model.say("Deleted “\(todo.title)”") { self.restoreTodo(gone) }
    }
}
