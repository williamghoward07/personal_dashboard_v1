import Foundation

/// Todos. Every change is also sent to Microsoft To Do here, so no caller can forget it.
extension StudyStore {
    public static let todoPushPath = "/api/microsoft/todo/push"

    @discardableResult
    public func addTodo(_ title: String, id: String = newID(), notes: String? = nil, dueDate: String? = nil, dueTime: String? = nil, listId: String? = nil,
                        parentId: String? = nil, workspaceId: String? = nil, starred: Bool = false) -> Todo? {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return nil }
        let todo = insert(Todo(id: id, dueDate: dueDate, dueTime: dueDate == nil ? nil : dueTime, listId: listId, notes: notes.nonBlank, parentId: parentId,
                               starred: starred, title: title, workspaceId: workspaceId), summary: "Add “\(title)”")
        push(todo.id, action: "create", title: title)
        return todo
    }

    public func setTodoDone(_ id: String, _ done: Bool) {
        guard let todo = row(Todo.self, id), (todo.completedAt != nil) != done else { return }
        update(Todo.self, id, [.completedAt: done ? .string(Instant.now()) : .null], summary: "\(done ? "Finish" : "Reopen") “\(todo.title)”")
        push(id, action: "update", title: todo.title, changes: ["completed": .bool(done)])
    }

    /// Saves only the fields that differ, and mirrors the ones To Do has.
    public func editTodo(_ id: String, _ fields: [Todo.CodingKeys: JSONValue]) {
        guard let todo = row(Todo.self, id), let old = try? JSONValue(encoding: todo) else { return }
        let changed = fields.filter { old[$0.key.stringValue] != $0.value }
        guard !changed.isEmpty else { return }
        update(Todo.self, id, changed, summary: "Edit “\(todo.title)”")
        let mirrored: Set<Todo.CodingKeys> = [.title, .notes, .dueDate, .dueTime, .listId, .starred]
        let changes = changed.filter { mirrored.contains($0.key) }
        if !changes.isEmpty {
            push(id, action: "update", title: todo.title, changes: Dictionary(uniqueKeysWithValues: changes.map { ($0.key.stringValue, $0.value) }))
        }
    }

    public func setTodoStarred(_ id: String, _ starred: Bool) { editTodo(id, [.starred: .bool(starred)]) }

    /// Always sent, even for a todo still waiting to be added: a lost reply can hide that the server already has it.
    @discardableResult
    public func deleteTodo(_ id: String) -> Deleted {
        guard let todo = row(Todo.self, id) else { return Deleted() }
        let effects = removal(Todo.table, id), gone = snapshot(effects)
        enqueue(PendingWrite(summary: "Delete “\(todo.title)”", write: .deleteTodo(id: id), effects: effects))
        return gone
    }

    /// Undoes `deleteTodo`: the todo, its steps and its links to sources come back, as new to Microsoft To Do.
    public func restoreTodo(_ gone: Deleted) {
        var gone = gone
        for i in gone.rows.indices where gone.rows[i].table == Todo.table {
            var row = gone.rows[i].row.object ?? [:]
            for key in ["mstodo_task_id", "mstodo_list_id", "mstodo_checklist_item_id"] where row[key] != nil { row[key] = .null }
            gone.rows[i].row = .object(row)
        }
        restore(gone)
        for r in gone.rows where r.table == Todo.table { push(r.id, action: "create", title: r.row["title"].string ?? "") }
    }

    /// Sends the todos To Do refused again, as they are now.
    public func retryTodoMirror() {
        for id in takeUnmirrored() {
            guard let todo = row(Todo.self, id), let now = try? JSONValue(encoding: todo) else { continue }
            var changes = Dictionary(uniqueKeysWithValues: ["title", "notes", "due_date", "due_time", "list_id", "starred"].map { ($0, now[$0]) })
            changes["completed"] = .bool(todo.completedAt != nil)
            push(id, action: todo.mstodoTaskId == nil ? "create" : "update", title: todo.title, changes: todo.mstodoTaskId == nil ? nil : changes)
        }
    }
    /// Gives up on them: the next pull may replace those todos with what To Do has.
    public func letTodoWin() { _ = takeUnmirrored() }

    private func push(_ id: String, action: String, title: String, changes: [String: JSONValue]? = nil) {
        var body: [String: JSONValue] = ["todo_id": .string(id), "action": .string(action)]
        if let changes { body["changes"] = .object(changes) }
        enqueue(PendingWrite(summary: "Send “\(title)” to Microsoft To Do", write: .site(path: Self.todoPushPath, body: .object(body)), bestEffort: true))
    }

    /// True while a change to a linked todo has not reached To Do. A pull then would undo it, because To Do wins.
    public var holdsTodoPull: Bool {
        !unmirrored.isEmpty || pending.contains { if case .site(Self.todoPushPath, _) = $0.write { true } else { false } }
    }

    public struct TodoPull: Sendable, Hashable {
        /// "ok", "not_connected", "needs_reconnect", "error" or "held".
        public var state: String, message: String?, syncedAt: String?
        public init(state: String, message: String? = nil, syncedAt: String? = nil) { self.state = state; self.message = message; self.syncedAt = syncedAt }
    }

    /// Brings in changes made in Microsoft To Do, then reloads todos.
    @discardableResult
    public func pullTodos() async -> TodoPull {
        if !unmirrored.isEmpty { retryTodoMirror() }
        await flush()
        guard !holdsTodoPull else {
            return TodoPull(state: "held", message: "Waiting: a change made here hasn't reached Microsoft To Do, and pulling now would undo it.")
        }
        do {
            let reply = try await remote.site(SiteRequest(.post, "/api/microsoft/todo/pull", timeout: 60))
            keep(reply, as: "todo-pull")
            await refresh([Todo.self, TodoList.self])
            return TodoPull(state: reply["state"].string ?? "ok", message: reply["error"].string, syncedAt: reply["syncedAt"].string)
        } catch { return TodoPull(state: "error", message: error.localizedDescription) }
    }

    @discardableResult
    public func addTodoList(_ name: String, color: String) -> TodoList {
        insert(TodoList(color: color, name: name.trimmed, sortOrder: nextOrder(rows(TodoList.self).map(\.sortOrder))), summary: "Add list “\(name)”")
    }

    func nextOrder(_ orders: [Int]) -> Int { (orders.max() ?? -1) + 1 }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
extension Optional where Wrapped == String {
    /// Blank text is stored as null, as the web forms do.
    var nonBlank: String? { flatMap { $0.trimmed.isEmpty ? nil : $0.trimmed } }
}
