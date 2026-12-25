import Foundation

/// The Daily Goals checklist and ring (lib/daily-goals).
public enum DailyGoals {
    public struct ChecklistTodo: Sendable, Hashable, Identifiable {
        public var todo: Todo
        public var overdue: Bool
        public var id: String { todo.id }
        public init(todo: Todo, overdue: Bool) { self.todo = todo; self.overdue = overdue }
    }

    /// Due today, open overdue, and (with `includeStarred` or `keepIds`) undated ones.
    /// Order: starred, then overdue, then due today.
    public static func selectChecklistTodos(_ todos: [Todo], todayKey: String, includeStarred: Bool = false,
                                            keepIds: Set<String> = []) -> [ChecklistTodo] {
        todos.filter { t in
            if let due = t.dueDate { return due == todayKey || (due < todayKey && t.completedAt == nil) }
            guard (includeStarred && t.starred) || keepIds.contains(t.id) else { return false }
            guard let done = t.completedAt else { return true }
            return LondonDay.key(of: done) == todayKey
        }
        .map { ChecklistTodo(todo: $0, overdue: $0.dueDate.map { $0 < todayKey } ?? false) }
        .stableSorted { a, b in
            if a.todo.starred != b.todo.starred { return a.todo.starred ? -1 : 1 }
            if a.overdue != b.overdue { return a.overdue ? -1 : 1 }
            let c = compare(a.todo.dueDate ?? "", b.todo.dueDate ?? "")
            return c == 0 ? compare(a.todo.createdAt, b.todo.createdAt) : c
        }
    }

    public static let checklistMaxOpen = 5

    public struct Capped<Row: Sendable>: Sendable {
        public let rows: [Row]
        /// Incomplete todos past the cap.
        public let hiddenCount: Int
        /// Completed todos folded away (ticked before this visit).
        public let doneCount: Int
        public init(rows: [Row], hiddenCount: Int, doneCount: Int) {
            self.rows = rows; self.hiddenCount = hiddenCount; self.doneCount = doneCount
        }
    }

    /// At most `maxOpen` incomplete rows; `keepIds` (ticked or added this visit) always stay in place.
    public static func capChecklist<Row: Identifiable & Sendable>(
        _ items: [Row], keepIds: Set<String>, maxOpen: Int = checklistMaxOpen, isDone: (Row) -> Bool
    ) -> Capped<Row> where Row.ID == String {
        var rows: [Row] = [], open = 0, hidden = 0, done = 0
        for item in items {
            let kept = keepIds.contains(item.id)
            if isDone(item) {
                if kept { rows.append(item) } else { done += 1 }
            } else if kept || open < maxOpen {
                rows.append(item); open += 1
            } else {
                hidden += 1
            }
        }
        return Capped(rows: rows, hiddenCount: hidden, doneCount: done)
    }
    public static func capChecklist(_ items: [ChecklistTodo], keepIds: Set<String>,
                                    maxOpen: Int = checklistMaxOpen) -> Capped<ChecklistTodo> {
        capChecklist(items, keepIds: keepIds, maxOpen: maxOpen) { $0.todo.completedAt != nil }
    }

    public struct Rollup: Sendable, Hashable {
        public let completed: Int
        public let total: Int
        /// Habits done today outside their schedule: a "+N" hint, never part of the ring.
        public let extraCompletions: Int
        public init(completed: Int, total: Int, extraCompletions: Int) {
            self.completed = completed; self.total = total; self.extraCompletions = extraCompletions
        }
    }

    /// Today's overall completion. Every input is already narrowed to what is due today.
    public static func rollup(todosDueToday: [Todo], educationTasksDueToday: [EducationTask],
                              followUpsDueToday: [FollowUp], habitSchedule: [HabitLogic.Schedule]) -> Rollup {
        let scheduled = habitSchedule.filter(\.scheduledToday)
        let total = todosDueToday.count + educationTasksDueToday.count + followUpsDueToday.count + scheduled.count
        let completed = todosDueToday.count { $0.completedAt != nil }
            + educationTasksDueToday.count { $0.completedAt != nil }
            + followUpsDueToday.count { $0.done || $0.completedAt != nil }
            + scheduled.count { $0.completedToday }
        return Rollup(completed: completed, total: total, extraCompletions: habitSchedule.count { $0.isExtraCompletion })
    }
}
