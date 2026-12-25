import Foundation
import StudyKit

/// What Today shows, worked out in one place so it can be tested.
struct TodayPlan {
    struct Suggestion: Equatable { var title: String, reason: String, symbol: String, route: Route }
    /// The session now or next, today or later.
    var next: SessionWithPrep?
    var isNow = false
    var suggestion: Suggestion?
    var todos: [DailyGoals.ChecklistTodo] = []
    var captured: [EducationTask] = []
    /// Assignments and dated work due within three days, or late.
    var work: [WorkItem] = []
    var followUps: [FollowUp] = []
    var habits: [HabitLogic.Schedule] = []
    /// What is left of today, or all of tomorrow once today is over.
    var agenda: [CalendarLogic.DayItem] = []
    var agendaDay = ""

    @MainActor init(_ store: StudyStore, keep: Set<String> = [], now: Date = Date()) {
        let today = LondonDay.key(now), sessions = SessionLogic.splitByTime(store.sessions(now: now), now: now).upcoming
        next = sessions.first
        isNow = next.flatMap { Instant.parse($0.start) }.map { $0 <= now } ?? false
        todos = DailyGoals.selectChecklistTodos(store.rows(Todo.self).filter { $0.parentId == nil }, todayKey: today, includeStarred: true, keepIds: keep)
            .filter { $0.todo.completedAt == nil || keep.contains($0.id) }
        captured = store.rows(EducationTask.self).filter { $0.dueDate.map { $0 <= today } ?? false && ($0.completedAt == nil || keep.contains($0.id)) }.sorted { ($0.dueDate ?? "", $0.id) < ($1.dueDate ?? "", $1.id) }
        // Prep has its own place at the top, so it isn't listed again as work.
        let soon = LondonDay.shift(today, 3), all = WorkLogic.lists(store.work(now: now), now: now)
        work = (all.pastDue + all.upcoming).filter { $0.source != .prep && $0.dueOn.map { $0 <= soon && $0 >= LondonDay.shift(today, -14) } ?? false }
        followUps = PeopleLogic.openFollowUps(store.rows(FollowUp.self)).filter { $0.dueDate.map { $0 <= today } ?? false }
        let week = LondonDay.week(now)
        habits = HabitLogic.schedule(store.rows(Habit.self), completions: store.rows(HabitCompletion.self).filter { week.contains($0.completedOn) }, todayKey: today)
            .filter { $0.scheduledToday || $0.completedToday }.sorted { ($0.habit.sortOrder, $0.habit.id) < ($1.habit.sortOrder, $1.habit.id) }

        let events = store.knownEvents
        agendaDay = today
        agenda = store.agenda(today, events: events, now: now).filter { item in
            if case .deadline = item { return false }; if case .task = item { return false }   // listed as work above
            return !Self.isOver(item, now)
        }
        if agenda.isEmpty { agendaDay = LondonDay.shift(today, 1); agenda = store.agenda(agendaDay, events: events, now: now) }
        suggestion = suggest(now, today)
    }

    static func isOver(_ item: CalendarLogic.DayItem, _ now: Date) -> Bool {
        let end: String? = switch item {
        case .calendar(let e): e.end ?? e.start
        case .session(let s): s.end ?? s.start
        case .routine(let r): Instant.parse(r.startAt).map { Instant.string($0.addingTimeInterval(Double(r.durationMinutes) * 60)) }
        default: nil
        }
        return Instant.parse(end).map { $0 <= now } ?? false
    }

    /// One thing worth doing now: prep for a session in the next day, then late or due work, then the first todo.
    private func suggest(_ now: Date, _ today: String) -> Suggestion? {
        if let s = next, !s.prepDone, !isNow, let start = Instant.parse(s.start), start.timeIntervalSince(now) < 86_400 {
            let left = s.readings.total + s.tasks.prep.total - s.readings.done - s.tasks.prep.done
            let reason = left > 0 ? "\(left) \(left == 1 ? "thing" : "things") left for \(s.moduleName)" : s.status == .red ? "Nothing added yet for \(s.moduleName)" : "Everything is ticked. Mark it as done."
            return .init(title: left > 0 ? "Do your prep" : s.status == .red ? "Check what to prepare" : "Hand in your prep", reason: reason, symbol: "book", route: .session(s.uid))
        }
        if let w = work.first(where: { !$0.done }), let due = w.dueOn, due <= LondonDay.shift(today, 1) {
            return .init(title: w.title, reason: due < today ? "This is late" : due == today ? "Due today" : "Due tomorrow", symbol: "doc.text", route: w.route)
        }
        if let t = todos.first(where: { $0.todo.completedAt == nil }) {
            return .init(title: t.todo.title, reason: t.overdue ? "This is late" : t.todo.starred ? "You starred this" : "Due today", symbol: "checkmark.circle", route: .todo(t.id))
        }
        return nil
    }
}
