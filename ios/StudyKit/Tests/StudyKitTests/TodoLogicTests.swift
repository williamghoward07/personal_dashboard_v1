import Testing
@testable import StudyKit

private func todo(_ id: String = newID(), due: String? = nil, time: String? = nil, done: String? = nil,
                  created: String = "2026-08-01T00:00:00.000Z", starred: Bool = false, parent: String? = nil) -> Todo {
    Todo(id: id, completedAt: done, dueDate: due, dueTime: time, parentId: parent, starred: starred, title: "Untitled",
         createdAt: created)
}

struct TodoLogicTests {
    /// A Wednesday.
    let today = "2026-08-05"

    @Test func buckets() {
        let g = TodoLogic.extendedGroups(
            [todo("o", due: "2026-08-01"), todo("t", due: today), todo("m", due: "2026-08-06"),
             todo("w", due: "2026-08-09"), todo("l", due: "2026-08-10"), todo("n")], todayKey: today)
        #expect(g.overdue.map(\.id) == ["o"])
        #expect(g.today.map(\.id) == ["t"])
        #expect(g.tomorrow.map(\.id) == ["m"])
        #expect(g.thisWeek.map(\.id) == ["w"])
        #expect(g.later.map(\.id) == ["l"])
        #expect(g.noDate.map(\.id) == ["n"])
    }
    @Test func bucketsSortByDueThenCreated() {
        let g = TodoLogic.extendedGroups([todo("a", due: "2026-08-20"), todo("b", due: "2026-08-15")], todayKey: today)
        #expect(g.later.map(\.id) == ["b", "a"])
    }
    @Test func completedStaysInItsBucket() {
        let g = TodoLogic.extendedGroups([todo("a", due: today, done: "2026-08-05T09:00:00.000Z")], todayKey: today)
        #expect(g.today.map(\.id) == ["a"])
    }

    private func due(_ date: String?, _ time: String? = nil, _ done: String? = nil) -> TodoLogic.DueLabel? {
        TodoLogic.formatDue(dueDate: date, dueTime: time, completedAt: done, todayKey: "2026-10-09")
    }
    @Test func dueLabels() {
        #expect(due(nil) == nil)
        #expect(due("2026-10-09", "14:30") == .init(label: "Today · 14:30", overdue: false))
        #expect(due("2026-10-10")?.label == "Tomorrow")
        #expect(due("2026-10-13", "09:00")?.label == "Tue · 09:00")
        #expect(due("2026-10-20")?.label == "Tue 20 Oct")
        #expect(due("2027-01-04")?.label == "Mon 4 Jan 2027")
        #expect(due("2026-10-08", "17:00") == .init(label: "Overdue · Yesterday · 17:00", overdue: true))
        #expect(due("2026-10-01", nil, "2026-10-02T00:00:00Z") == .init(label: "Thu 1 Oct", overdue: false))
    }

    @Test func syncedChangesDropAppOnlyFields() {
        let out = TodoLogic.syncedChanges(.init(title: "x", dueTime: .some("09:00"), parentId: .some(nil), workspaceId: .some("w")))
        #expect(out == .init(title: "x", dueTime: .some("09:00")))
    }
    @Test func changedFieldsKeepsOnlyRealChanges() {
        var t = todo("t", due: "2026-10-10")
        t.title = "Read chapter 4"
        #expect(TodoLogic.changedFields(t, .init(title: "Read chapter 4", dueTime: .some("14:00"))) == .init(dueTime: .some("14:00")))
        #expect(TodoLogic.changedFields(t, .init(dueDate: .some(nil))) == .init(dueDate: .some(nil)))
        #expect(TodoLogic.changedFields(t, .init(notes: .some(nil))).isEmpty)
    }
    @Test func syncedUsesTaskOrStepId() {
        var task = todo(), step = todo(parent: "p")
        task.mstodoTaskId = "a"
        #expect(TodoLogic.isSynced(task))
        #expect(!TodoLogic.isSynced(step))
        step.mstodoChecklistItemId = "s"
        #expect(TodoLogic.isSynced(step))
    }

    @Test func groupsByParent() {
        let g = TodoLogic.groupByParent([todo("pa"), todo("pb"), todo("ca", parent: "pa"), todo("c2", parent: "pa"),
                                         todo("cb", parent: "pb")])
        #expect(g.topLevel.map(\.id) == ["pa", "pb"])
        #expect(g.childrenByParent["pa"]?.map(\.id) == ["ca", "c2"])
        #expect(g.childrenByParent["pb"]?.map(\.id) == ["cb"])
        #expect(TodoLogic.groupByParent([todo("a")]).childrenByParent.isEmpty)
    }

    @Test func listOrderAndSections() {
        let items = [todo("undated"), todo("later", due: "2026-08-20"), todo("today", due: today),
                     todo("over", due: "2026-08-01"), todo("star", starred: true),
                     todo("done1", done: "2026-08-04T10:00:00Z"), todo("done2", done: "2026-08-05T10:00:00Z"),
                     todo("sub", parent: "today")]
        #expect(TodoLogic.sorted(items.filter { $0.parentId == nil }, todayKey: today).map(\.id)
                == ["star", "over", "today", "later", "undated", "done2", "done1"])
        let visible = TodoLogic.visible(items, recentlyCompleted: ["done1"], todayKey: today)
        #expect(visible.map(\.id) == ["star", "over", "today", "later", "undated", "done1"])
        let sections = TodoLogic.listSections(visible, todayKey: today)
        #expect(sections.map(\.label) == ["Overdue", "Today", "Later"])
        #expect(sections[2].todos.map(\.id) == ["star", "later", "undated", "done1"])
        #expect(TodoLogic.starredCount(items) == 1)
    }
    @Test func filters() {
        var t = todo("a", starred: true)
        t.title = "Essay"; t.notes = "Rivers"; t.listId = "l"; t.workspaceId = "w"
        #expect(TodoLogic.matches(t, .init(listId: "l", starredOnly: true, workspaceId: "w", search: " river ")))
        #expect(!TodoLogic.matches(t, .init(listId: "x")))
        #expect(!TodoLogic.matches(t, .init(search: "glacier")))
    }
    @Test func completedByLondonDay() {
        // 23:30 UTC on the 4th is the 5th in London.
        let s = TodoLogic.completedSections(
            [todo("a", done: "2026-08-04T12:00:00Z"), todo("b", done: "2026-08-04T23:30:00Z"), todo("c")], todayKey: today)
        #expect(s.map(\.label) == ["Today", "2026-08-04"])
        #expect(s.map { $0.todos.map(\.id) } == [["b"], ["a"]])
    }
}
