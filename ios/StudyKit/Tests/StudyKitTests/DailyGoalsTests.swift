import Testing
@testable import StudyKit

private func todo(_ id: String, due: String? = nil, done: String? = nil, starred: Bool = false) -> Todo {
    Todo(id: id, completedAt: done, dueDate: due, starred: starred, title: "Untitled", createdAt: "2026-08-01T00:00:00.000Z")
}

struct DailyGoalsTests {
    let today = "2026-08-05"

    private func select(_ todos: [Todo], starred: Bool = false, keep: Set<String> = []) -> [String] {
        DailyGoals.selectChecklistTodos(todos, todayKey: today, includeStarred: starred, keepIds: keep).map(\.id)
    }

    @Test func dueTodayInAnyState() {
        #expect(select([todo("a", due: today, done: "2026-08-05T09:00:00.000Z"), todo("b", due: today)]).sorted() == ["a", "b"])
    }
    @Test func overdue() {
        let r = DailyGoals.selectChecklistTodos([todo("c", due: "2026-08-01")], todayKey: today)
        #expect(r.count == 1 && r[0].overdue)
        #expect(select([todo("d", due: "2026-08-01", done: "2026-08-01T09:00:00.000Z")]).isEmpty)
    }
    @Test func excludesFutureAndUndated() {
        #expect(select([todo("e", due: "2026-08-10"), todo("f")]).isEmpty)
    }
    @Test func overdueFirst() {
        #expect(select([todo("g", due: today), todo("h", due: "2026-08-01")]) == ["h", "g"])
    }
    @Test func starredUndatedOnlyWhenAsked() {
        let t = [todo("i", starred: true)]
        #expect(select(t).isEmpty)
        #expect(select(t, starred: true) == ["i"])
    }
    @Test func starredUndatedKeptOnTheDayTicked() {
        #expect(select([todo("j", done: "2026-08-04T23:30:00.000Z", starred: true),
                        todo("k", done: "2026-08-04T12:00:00.000Z", starred: true)], starred: true) == ["j"])
    }
    @Test func keepsTouchedUnstarred() {
        #expect(select([todo("q")], starred: true, keep: ["q"]) == ["q"])
    }
    @Test func noStarredFuture() {
        #expect(select([todo("l", due: "2026-08-10", starred: true)], starred: true).isEmpty)
    }
    @Test func starredThenOverdueThenToday() {
        #expect(select([todo("m", due: today), todo("n", due: "2026-08-01"), todo("o", starred: true),
                        todo("p", due: today, starred: true)], starred: true) == ["o", "p", "n", "m"])
    }

    private func open(_ id: String) -> Todo { todo(id) }
    private func done(_ id: String) -> Todo { todo(id, done: "2026-08-05T09:00:00.000Z") }
    private func cap(_ items: [Todo], _ keep: Set<String> = [], _ max: Int = DailyGoals.checklistMaxOpen)
        -> DailyGoals.Capped<Todo> {
        DailyGoals.capChecklist(items, keepIds: keep, maxOpen: max) { $0.completedAt != nil }
    }
    @Test func capsAtFiveOpen() {
        let r = cap(["a", "b", "c", "d", "e", "f", "g"].map(open))
        #expect(r.rows.map(\.id) == ["a", "b", "c", "d", "e"])
        #expect(r.hiddenCount == 2 && r.doneCount == 0)
    }
    @Test func foldsCompleted() {
        let r = cap([done("a"), open("b"), done("c")])
        #expect(r.rows.map(\.id) == ["b"])
        #expect(r.doneCount == 2 && r.hiddenCount == 0)
    }
    @Test func keptTickedRowsTakeNoSlot() {
        let r = cap([open("a"), done("b"), open("c"), open("d"), open("e"), open("f"), open("g")], ["b"])
        #expect(r.rows.map(\.id) == ["a", "b", "c", "d", "e", "f"])
        #expect(r.hiddenCount == 1 && r.doneCount == 0)
    }
    @Test func keptOpenRowShowsPastTheCap() {
        let r = cap(["a", "b", "c", "d", "e", "new"].map(open), ["new"])
        #expect(r.rows.map(\.id) == ["a", "b", "c", "d", "e", "new"])
        #expect(r.hiddenCount == 0)
    }
    @Test func customCap() {
        let r = cap(["a", "b", "c"].map(open), [], 1)
        #expect(r.rows.map(\.id) == ["a"] && r.hiddenCount == 2)
    }

    private func habit(_ frequency: String, target: Int? = nil) -> Habit {
        Habit(id: "habit-1", frequencyType: frequency, isActive: true, weeklyTarget: target)
    }
    private func completion(_ day: String) -> HabitCompletion { HabitCompletion(completedOn: day, habitId: "habit-1") }

    @Test func emptyRollup() {
        let r = DailyGoals.rollup(todosDueToday: [], educationTasksDueToday: [], followUpsDueToday: [], habitSchedule: [])
        #expect(r == .init(completed: 0, total: 0, extraCompletions: 0))
    }
    @Test func rollupSumsEverything() {
        let r = DailyGoals.rollup(
            todosDueToday: [done("a"), open("b")], educationTasksDueToday: [EducationTask()],
            followUpsDueToday: [FollowUp(completedAt: "2026-08-05T09:00:00.000Z"), FollowUp()],
            habitSchedule: HabitLogic.schedule([habit("daily")], completions: [completion("2026-08-05")], todayKey: today))
        #expect(r == .init(completed: 3, total: 6, extraCompletions: 0))
    }
    @Test func followUpDoneFlagCounts() {
        let r = DailyGoals.rollup(todosDueToday: [], educationTasksDueToday: [], followUpsDueToday: [FollowUp(done: true)],
                                  habitSchedule: [])
        #expect(r.completed == 1)
    }
    @Test func extraCreditStaysOutOfTheRing() {
        let schedule = HabitLogic.schedule([habit("times_per_week", target: 1)],
                                           completions: [completion("2026-08-03"), completion("2026-08-04")],
                                           todayKey: "2026-08-04")
        let r = DailyGoals.rollup(todosDueToday: [], educationTasksDueToday: [], followUpsDueToday: [], habitSchedule: schedule)
        #expect(r == .init(completed: 0, total: 0, extraCompletions: 1))
    }
}
