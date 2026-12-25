import Foundation

/// Todo grouping, due labels, edits and list rules (lib/todos, TodosBoard.tsx).
public enum TodoLogic {
    // MARK: Extended view

    public struct ExtendedGroups: Sendable, Hashable {
        public var overdue, today, tomorrow, thisWeek, later, noDate: [Todo]
        public init(overdue: [Todo] = [], today: [Todo] = [], tomorrow: [Todo] = [], thisWeek: [Todo] = [],
                    later: [Todo] = [], noDate: [Todo] = []) {
            self.overdue = overdue; self.today = today; self.tomorrow = tomorrow
            self.thisWeek = thisWeek; self.later = later; self.noDate = noDate
        }
    }

    /// Buckets by due date; "this week" runs through the coming Sunday.
    public static func extendedGroups(_ todos: [Todo], todayKey: String) -> ExtendedGroups {
        let tomorrow = LondonDay.shift(todayKey, 1), weekEnd = LondonDay.shift(LondonDay.monday(of: todayKey), 6)
        var g = ExtendedGroups()
        for todo in todos {
            guard let due = todo.dueDate else { g.noDate.append(todo); continue }
            if due < todayKey { g.overdue.append(todo) }
            else if due == todayKey { g.today.append(todo) }
            else if due == tomorrow { g.tomorrow.append(todo) }
            else if due <= weekEnd { g.thisWeek.append(todo) }
            else { g.later.append(todo) }
        }
        g.overdue = g.overdue.stableSorted(byDueThenCreated)
        g.thisWeek = g.thisWeek.stableSorted(byDueThenCreated)
        g.later = g.later.stableSorted(byDueThenCreated)
        g.noDate = g.noDate.stableSorted { compare($0.createdAt, $1.createdAt) }
        return g
    }

    private static func byDueThenCreated(_ a: Todo, _ b: Todo) -> Int {
        var c = compare(a.dueDate ?? "", b.dueDate ?? "")
        if c == 0 { c = compare(a.dueTime ?? "", b.dueTime ?? "") }
        return c == 0 ? compare(a.createdAt, b.createdAt) : c
    }

    // MARK: Due label

    public struct DueLabel: Sendable, Hashable {
        /// e.g. "Today · 14:30", "Fri · 09:00", "Mon 3 Nov", "Overdue · Tue 7 Oct"
        public let label: String
        public let overdue: Bool
        public init(label: String, overdue: Bool) { self.label = label; self.overdue = overdue }
    }

    /// Nil when there is no date.
    public static func formatDue(dueDate: String?, dueTime: String?, completedAt: String?, todayKey: String) -> DueLabel? {
        guard let dueDate, !dueDate.isEmpty else { return nil }
        let overdue = completedAt == nil && dueDate < todayKey
        let day = dayName(dueDate, todayKey)
        let when = if let dueTime, !dueTime.isEmpty { "\(day) · \(dueTime)" } else { day }
        return DueLabel(label: overdue ? "Overdue · \(when)" : when, overdue: overdue)
    }
    public static func formatDue(_ todo: Todo, todayKey: String) -> DueLabel? {
        formatDue(dueDate: todo.dueDate, dueTime: todo.dueTime, completedAt: todo.completedAt, todayKey: todayKey)
    }

    private static func dayName(_ due: String, _ today: String) -> String {
        let diff = LondonDay.days(from: today, to: due)
        if diff == 0 { return "Today" }
        if diff == 1 { return "Tomorrow" }
        if diff == -1 { return "Yesterday" }
        guard let p = EnglishDate.parts(due) else { return due }
        let weekday = EnglishDate.shortWeekday(p.weekday)
        // This coming week: the weekday alone is unambiguous.
        if diff > 1 && diff < 7 { return weekday }
        let year = due.prefix(4) == today.prefix(4) ? "" : " \(p.year)"
        return "\(weekday) \(p.day) \(EnglishDate.abbrev(p.month))\(year)"
    }

    // MARK: Edits

    /// The fields an editor can change. Outer nil means untouched; `.some(nil)` clears the field.
    public struct Patch: Sendable, Hashable {
        public var title: String?
        public var notes, dueDate, dueTime, listId, parentId, workspaceId: String??
        public var starred: Bool?
        public init(title: String? = nil, notes: String?? = nil, dueDate: String?? = nil, dueTime: String?? = nil,
                    listId: String?? = nil, parentId: String?? = nil, workspaceId: String?? = nil, starred: Bool? = nil) {
            self.title = title; self.notes = notes; self.dueDate = dueDate; self.dueTime = dueTime
            self.listId = listId; self.parentId = parentId; self.workspaceId = workspaceId; self.starred = starred
        }
        public var isEmpty: Bool { self == Patch() }
    }

    /// The part of an edit that is mirrored to the linked To Do task.
    public static func syncedChanges(_ patch: Patch) -> Patch {
        var out = patch
        out.parentId = nil; out.workspaceId = nil
        return out
    }

    /// Only the fields that actually differ, so a no-op save pushes nothing.
    public static func changedFields(_ todo: Todo, _ patch: Patch) -> Patch {
        func changed<T: Equatable>(_ new: T?, _ old: T) -> T? { new == old ? nil : new }
        return Patch(title: changed(patch.title, todo.title), notes: changed(patch.notes, todo.notes),
                     dueDate: changed(patch.dueDate, todo.dueDate), dueTime: changed(patch.dueTime, todo.dueTime),
                     listId: changed(patch.listId, todo.listId), parentId: changed(patch.parentId, todo.parentId),
                     workspaceId: changed(patch.workspaceId, todo.workspaceId), starred: changed(patch.starred, todo.starred))
    }

    /// Linked to To Do: a task, or a checklist step for a subtask.
    public static func isSynced(_ todo: Todo) -> Bool {
        todo.parentId?.isEmpty == false ? todo.mstodoChecklistItemId != nil : todo.mstodoTaskId != nil
    }

    // MARK: Subtasks

    public struct ParentGroups: Sendable, Hashable {
        public var topLevel: [Todo]
        public var childrenByParent: [String: [Todo]]
        public init(topLevel: [Todo] = [], childrenByParent: [String: [Todo]] = [:]) {
            self.topLevel = topLevel; self.childrenByParent = childrenByParent
        }
    }

    public static func groupByParent(_ todos: [Todo]) -> ParentGroups {
        var g = ParentGroups()
        for todo in todos {
            if let parent = todo.parentId, !parent.isEmpty { g.childrenByParent[parent, default: []].append(todo) }
            else { g.topLevel.append(todo) }
        }
        return g
    }

    // MARK: The Todos list

    public struct Filter: Sendable, Hashable {
        public var listId: String?
        public var starredOnly: Bool
        public var workspaceId: String?
        public var search: String
        public init(listId: String? = nil, starredOnly: Bool = false, workspaceId: String? = nil, search: String = "") {
            self.listId = listId; self.starredOnly = starredOnly; self.workspaceId = workspaceId; self.search = search
        }
    }

    public struct Section: Sendable, Hashable, Identifiable {
        public var id: String { label }
        public let label: String
        public let todos: [Todo]
        public init(label: String, todos: [Todo]) { self.label = label; self.todos = todos }
    }

    public static func matches(_ todo: Todo, _ filter: Filter) -> Bool {
        let q = filter.search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return (filter.listId == nil || todo.listId == filter.listId)
            && (!filter.starredOnly || todo.starred)
            && (filter.workspaceId == nil || todo.workspaceId == filter.workspaceId)
            && (q.isEmpty || "\(todo.title) \(todo.notes ?? "")".lowercased().contains(q))
    }

    /// Incomplete first (starred, overdue, soonest due, undated last), then completed, latest first.
    public static func sorted(_ todos: [Todo], todayKey: String) -> [Todo] {
        todos.stableSorted { a, b in
            let aDone = a.completedAt != nil, bDone = b.completedAt != nil
            if aDone != bDone { return aDone ? 1 : -1 }
            if aDone { return compare(b.completedAt ?? "", a.completedAt ?? "") }
            if a.starred != b.starred { return a.starred ? -1 : 1 }
            let aOver = a.dueDate.map { $0 < todayKey } ?? false, bOver = b.dueDate.map { $0 < todayKey } ?? false
            if aOver != bOver { return aOver ? -1 : 1 }
            switch (a.dueDate, b.dueDate) {
            case (nil, nil): return compare(a.createdAt, b.createdAt)
            case (nil, _): return 1
            case (_, nil): return -1
            default: return byDueThenCreated(a, b)
            }
        }
    }

    /// The top-level rows of the list and extended views. `recentlyCompleted` keeps just-ticked rows in place.
    public static func visible(_ todos: [Todo], filter: Filter = Filter(), recentlyCompleted: Set<String> = [],
                               todayKey: String) -> [Todo] {
        sorted(groupByParent(todos).topLevel.filter {
            matches($0, filter) && ($0.completedAt == nil || recentlyCompleted.contains($0.id))
        }, todayKey: todayKey)
    }

    /// "Overdue", "Today" and "Later" (which holds the undated), empty ones dropped.
    public static func listSections(_ sorted: [Todo], todayKey: String) -> [Section] {
        [Section(label: "Overdue", todos: sorted.filter { $0.dueDate.map { $0 < todayKey } ?? false }),
         Section(label: "Today", todos: sorted.filter { $0.dueDate == todayKey }),
         Section(label: "Later", todos: sorted.filter { $0.dueDate.map { $0 > todayKey } ?? true })]
            .filter { !$0.todos.isEmpty }
    }

    public static func starredCount(_ todos: [Todo]) -> Int {
        groupByParent(todos).topLevel.count { $0.starred && $0.completedAt == nil }
    }

    /// The Completed view: by London day of completion, newest day and newest tick first.
    /// The label is "Today" or the day key.
    public static func completedSections(_ todos: [Todo], filter: Filter = Filter(), todayKey: String) -> [Section] {
        var byDay: [String: [Todo]] = [:]
        for todo in todos where matches(todo, filter) {
            guard let done = todo.completedAt else { continue }
            byDay[LondonDay.key(of: done) ?? String(done.prefix(10)), default: []].append(todo)
        }
        return byDay.keys.sorted(by: >).map { day in
            Section(label: day == todayKey ? "Today" : day,
                    todos: byDay[day]!.stableSorted { compare($1.completedAt ?? "", $0.completedAt ?? "") })
        }
    }
}
