import Testing
@testable import StudyKit

struct EducationLogicTests {
    private func task(_ id: String, _ due: String?, status: String? = nil, module: String? = "m") -> CourseworkTask {
        CourseworkTask(id: id, dueDate: due, moduleId: module, status: status, title: id)
    }
    private let today = "2026-11-10"
    private func risk(_ due: String?, _ minutes: Int, status: String? = nil) -> EducationLogic.TaskRisk? {
        EducationLogic.taskRisk(task("t", due, status: status), minutesLogged: minutes, today: today)
    }

    @Test func unflagged() {
        #expect(risk(nil, 0) == nil)
        #expect(risk("2026-11-12", 0, status: "Done") == nil)
        #expect(risk("2026-11-09", 0) == nil)
    }
    @Test func levels() {
        #expect(risk("2026-11-10", 0)?.riskLevel == .high)
        #expect(risk("2026-11-13", 59)?.riskLevel == .high)
        #expect(risk("2026-11-14", 0)?.riskLevel == .medium)
        #expect(risk("2026-11-17", 0)?.riskLevel == .medium)
        #expect(risk("2026-11-18", 0)?.riskLevel == .low)
        #expect(risk("2026-11-11", 60)?.riskLevel == .low)
        #expect(risk("2026-11-17", 0)?.daysUntilDue == 7)
    }
    @Test func atRiskList() {
        let tasks = [task("later", "2026-11-16"), task("soon", "2026-11-11"), task("worked", "2026-11-11"),
                     task("other", "2026-11-11", module: "x")]
        let list = EducationLogic.atRisk(tasks, logs: [TaskTimeLog(minutesSpent: 40, taskId: "worked"), TaskTimeLog(minutesSpent: 30, taskId: "worked"),
                                                       TaskTimeLog(minutesSpent: 5, taskId: "soon")], moduleIds: ["m"], today: today)
        #expect(list.map(\.id) == ["soon", "later"])
        #expect(EducationLogic.riskLabel(list[0]) == "1d left · 5m logged")
    }
    @Test func undatedLast() {
        let list = EducationLogic.byDueDate([task("n", nil), task("b", "2026-12-01"), task("a", "2026-11-01")], moduleIds: ["m"])
        #expect(list.map(\.id) == ["a", "b", "n"])
    }
}

struct BibleLogicTests {
    @Test func books() {
        #expect(BibleLogic.books.count == 66)
        #expect(BibleLogic.books.map(\.order) == Array(1...66))
        #expect(BibleLogic.books.filter { $0.testament == .old }.count == 39)
        #expect(BibleLogic.books.filter { $0.testament == .new }.count == 27)
        #expect(BibleLogic.isValidBookName("Romans"))
        #expect(!BibleLogic.isValidBookName("Romanss") && !BibleLogic.isValidBookName(""))
        #expect(BibleLogic.bookOrder(of: "Genesis") == 1 && BibleLogic.bookOrder(of: "Revelation") == 66 && BibleLogic.bookOrder(of: "Romans") == 45)
        #expect(BibleLogic.bookOrder(of: "Not A Book") == nil)
    }
    @Test func references() {
        func ref(_ b: String, _ c: Int, _ s: Int?, _ e: Int?) -> String { BibleLogic.formatReference(book: b, chapter: c, verseStart: s, verseEnd: e) }
        #expect(ref("Psalms", 23, nil, nil) == "Psalms 23")
        #expect(ref("John", 3, 16, nil) == "John 3:16")
        #expect(ref("John", 3, 16, 16) == "John 3:16")
        #expect(ref("Romans", 8, 1, 17) == "Romans 8:1-17")
    }
    @Test func prompt() {
        let p = BibleLogic.buildPrompt(reference: "Romans 8:1-17", note: "what does 'no condemnation' mean")
        #expect(p.contains("Romans 8:1-17") && p.contains("what does 'no condemnation' mean"))
        #expect(!p.lowercased().contains("the text reads") && !p.lowercased().contains("quote:"))
        #expect(BibleLogic.prompt(for: "John 3:16", note: "  ").contains(BibleLogic.defaultNote))
    }
    @Test func progress() {
        let sessions = [BibleStudySession(id: "2", sessionNumber: 2), BibleStudySession(id: "1", completedAt: "x", sessionNumber: 1),
                        BibleStudySession(id: "3", sessionNumber: 3)]
        #expect(BibleLogic.currentSession(sessions)?.id == "2")
        #expect(BibleLogic.progress(sessions) == .init(done: 1, total: 3))
    }
    @Test func importAccepts() throws {
        let study = try BibleLogic.parseImport(#"{"title":"T","sessions":[{"passage":{"book":"Romans","chapter":8},"questions":["a","b"]}]}"#)
        #expect(study["title"] == "T")
        #expect(try BibleLogic.parseImport(#"{"title":"T"}"#)["title"] == "T")
    }
    @Test func importRejects() {
        #expect(throws: BibleLogic.ImportError(BibleLogic.invalidJSONMessage)) { try BibleLogic.parseImport("{\"title\": ") }
        #expect(throws: BibleLogic.ImportError("Session 2 has 1 questions; must be 2-4")) {
            try BibleLogic.parseImport(#"{"sessions":[{"questions":["a","b"]},{"questions":["a"]}]}"#)
        }
    }
}
