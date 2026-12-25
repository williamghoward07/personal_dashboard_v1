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

    public func deleteTodo(_ id: String) {
        guard let todo = row(Todo.self, id) else { return }
        // Never reached the server: forget it rather than create and delete it.
        if pending.contains(where: { if case .insert(Todo.table, _, _, _) = $0.write { $0.effects.contains { $0.id == id } } else { false } }), sync == .offline {
            return cancelUnsent(id, table: Todo.table)
        }
        enqueue(PendingWrite(summary: "Delete “\(todo.title)”", write: .deleteTodo(id: id), effects: removal(Todo.table, id)))
    }

    /// Puts back a todo that was just deleted, with its steps, as new to Microsoft To Do.
    public func restoreTodo(_ todo: Todo, steps: [Todo] = []) {
        for var row in [todo] + steps {
            row.mstodoTaskId = nil; row.mstodoListId = nil; row.mstodoChecklistItemId = nil
            insert(row, summary: "Restore “\(row.title)”")
            push(row.id, action: "create", title: row.title)
        }
    }

    private func push(_ id: String, action: String, title: String, changes: [String: JSONValue]? = nil) {
        var body: [String: JSONValue] = ["todo_id": .string(id), "action": .string(action)]
        if let changes { body["changes"] = .object(changes) }
        enqueue(PendingWrite(summary: "Send “\(title)” to Microsoft To Do", write: .site(path: Self.todoPushPath, body: .object(body)), bestEffort: true))
    }

    /// True while a change to a linked todo has not reached To Do. A pull then would undo it, because To Do wins.
    public var holdsTodoPull: Bool {
        mirrorWarning != nil || pending.contains { if case .site(Self.todoPushPath, _) = $0.write { true } else { false } }
    }

    public struct TodoPull: Sendable, Hashable {
        /// "ok", "not_connected", "needs_reconnect", "error" or "held".
        public var state: String, message: String?, syncedAt: String?
        public init(state: String, message: String? = nil, syncedAt: String? = nil) { self.state = state; self.message = message; self.syncedAt = syncedAt }
    }

    /// Brings in changes made in Microsoft To Do, then reloads todos.
    @discardableResult
    public func pullTodos() async -> TodoPull {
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
