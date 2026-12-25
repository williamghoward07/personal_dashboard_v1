import Foundation
import Testing
@testable import StudyKit

private func course(_ id: String, _ code: String?, _ name: String) -> BbCourse {
    BbCourse(id: id, moduleCode: code, name: name, url: "https://blackboard.durham.ac.uk/ultra/courses/_\(id)_1/outline")
}
private let courses = [
    course("c1081", "GEOG1081", "Physical Geography"), course("c1061", "GEOG1061", "Environment and Society"),
    course("c1222", "GEOG1222", "Geographic Research"), course("corg", nil, "Academic Integrity (UG)"),
]

private func assignment(_ id: String, _ title: String, course: String = "c1081", due: String? = nil,
                        status: String = "not_submitted", formative: Bool? = nil, done: String? = nil,
                        removed: String? = nil) -> BbAssignment {
    BbAssignment(id: id, courseId: course, doneAt: done, dueAt: due, isFormative: formative, removedAt: removed,
                 status: status, title: title, url: "https://blackboard.durham.ac.uk/ultra/a/\(id)")
}

private func keyDate(_ id: String, _ dueOn: String, title: String = "Formative Discussion Post I", category: String = "formative",
                     course: String = "c1081", announcement: String? = nil, content: String? = "content-1", document: String? = nil,
                     dueAt: String? = nil, forType: String? = nil, quote: String = "Formative Discussion Post I, due 13 November",
                     status: String = "suggested", assignment: String? = nil, done: String? = nil) -> BbKeyDate {
    BbKeyDate(id: id, announcementId: announcement, assignmentId: assignment, category: category, contentId: content,
              courseId: course, documentId: document, doneAt: done, dueAt: dueAt, dueOn: dueOn, forSessionType: forType,
              quote: quote, status: status, title: title)
}

private func session(_ uid: String, _ start: String, end: String? = nil, code: String? = "GEOG1081",
                     name: String = "Physical Geography", type: String = "Lecture", source: SessionLogic.Source = .timetable,
                     prepDone: Bool = false, status: SessionLogic.PrepStatus = .red) -> SessionWithPrep {
    let s = TimetableSession(uid: uid, title: "\(code ?? ""): \(name) - \(type)", moduleCode: code, moduleName: name, type: type,
                             start: start, end: end ?? Instant.string(at(start).addingTimeInterval(3600)), location: "ER201")
    return SessionWithPrep(s, source: source, prepDone: prepDone, status: status)
}

private let now = at("2026-11-12T10:00:00Z")

private func build(assignments: [BbAssignment] = [], keyDates: [BbKeyDate] = [], sessions: [SessionWithPrep] = [],
                   contentUrls: [String: String] = [:], announcementUrls: [String: String] = [:],
                   documents: [String: String] = [:], at time: Date = now) -> [WorkLogic.WorkItem] {
    WorkLogic.toWorkItems(courses: courses, assignments: assignments, keyDates: keyDates, sessions: sessions,
                          contentUrlById: contentUrls, announcementUrlById: announcementUrls, documentContentId: documents, now: time)
}
private func keys(_ items: [WorkLogic.WorkItem]) -> [String] { items.map(\.key) }
private func one(_ items: [WorkLogic.WorkItem], _ key: String) -> WorkLogic.WorkItem { items.first { $0.key == key }! }

struct WorkCategoryTests {
    @Test func flagThenTitle() {
        func cat(_ f: Bool?, _ t: String) -> WorkLogic.Category { WorkLogic.category(isFormative: f, title: t) }
        #expect(cat(true, "Essay") == .formative)
        #expect(cat(false, "Formative Essay") == .summative)
        #expect(cat(nil, "Summative Essay due 16th February 2027 by 2pm (CMP002/ESFN41)") == .summative)
        #expect(cat(nil, "Formative Essay due 24th November 2026 by 2pm") == .formative)
        #expect(cat(nil, "Recognising Plagiarism Quiz") == .test)
        #expect(cat(nil, "GIS Test") == .test)
        #expect(cat(nil, "Fieldwork reflection") == .other)
    }
    @Test func labels() {
        #expect(WorkLogic.Category.allCases.map(\.label)
                == ["Summative", "Formative", "Tests", "Tutorial work", "Session tasks", "Other", "Lecture prep"])
    }
}

struct WorkAssignmentTests {
    @Test func blackboardBeatsDoneAt() {
        let items = build(assignments: [
            assignment("a", "Formative Essay due 24th November 2026 by 2pm", status: "submitted", done: "2026-11-10T00:00:00Z"),
            assignment("b", "Recognising Plagiarism Quiz", course: "corg", status: "graded"),
            assignment("c", "Reflective log", done: "2026-11-10T00:00:00Z"), assignment("d", "Reflective log 2"),
        ])
        #expect(one(items, "bba:a").done && one(items, "bba:a").doneVia == .blackboard && one(items, "bba:a").bbStatus == "submitted")
        #expect(one(items, "bba:b").done && one(items, "bba:b").doneVia == .blackboard && one(items, "bba:b").bbStatus == "graded")
        #expect(one(items, "bba:c").done && one(items, "bba:c").doneVia == .dashboard)
        #expect(!one(items, "bba:d").done && one(items, "bba:d").doneVia == nil)
    }
    @Test func londonDayCourseAndLinks() {
        let i = one(build(assignments: [assignment("sum", "Summative Essay due 16th February 2027 by 2pm (CMP002/ESFN41)",
                                                   course: "c1061", due: "2027-02-16T14:00:00Z")]), "bba:sum")
        #expect(i.source == .assignment && i.category == .summative)
        #expect(i.moduleCode == "GEOG1061" && i.courseName == "Environment and Society")
        #expect(i.dueOn == "2027-02-16" && i.dueAt == "2027-02-16T14:00:00Z")
        #expect(i.ai == nil && i.assignmentId == "sum")
        #expect(i.url == "https://blackboard.durham.ac.uk/ultra/a/sum")
    }
    @Test func lateEveningBst() {
        #expect(one(build(assignments: [assignment("x", "Post", due: "2026-10-20T23:30:00Z")]), "bba:x").dueOn == "2026-10-21")
    }
    @Test func orgCourse() {
        let i = one(build(assignments: [assignment("q", "Recognising Plagiarism Quiz", course: "corg")]), "bba:q")
        #expect(i.moduleCode == nil && i.courseName == "Academic Integrity (UG)" && i.dueOn == nil)
    }
    @Test func removedLeftOut() { #expect(build(assignments: [assignment("gone", "Old", removed: "2026-11-01T00:00:00Z")]).isEmpty) }
}

struct WorkKeyDateTests {
    @Test func suggestedAndConfirmed() {
        let items = build(keyDates: [
            keyDate("s", "2026-11-13"),
            keyDate("c", "2026-12-11", title: "Formative Discussion Posts", announcement: "ann", content: nil, status: "confirmed"),
            keyDate("d", "2026-11-20", status: "dismissed"),
        ], contentUrls: ["content-1": "https://blackboard.durham.ac.uk/content-1"],
           announcementUrls: ["ann": "https://blackboard.durham.ac.uk/ann"])
        #expect(keys(items) == ["kd:s", "kd:c"])
        let s = one(items, "kd:s")
        #expect(s.source == .keyDate && s.category == .formative && s.dueOn == "2026-11-13" && s.dueAt == nil && !s.done)
        #expect(s.ai?.status == "suggested" && s.ai?.quote == "Formative Discussion Post I, due 13 November")
        #expect(s.ai?.sourceUrl == "https://blackboard.durham.ac.uk/content-1")
        #expect(s.url == "https://blackboard.durham.ac.uk/content-1" && s.keyDateId == "s")
        #expect(one(items, "kd:c").ai?.status == "confirmed")
        #expect(one(items, "kd:c").ai?.sourceUrl == "https://blackboard.durham.ac.uk/ann")
    }
    @Test func handbookLink() {
        let items = build(keyDates: [keyDate("h", "2027-01-15", content: nil, document: "doc")],
                          contentUrls: ["handbook": "https://blackboard.durham.ac.uk/handbook"], documents: ["doc": "handbook"])
        #expect(one(items, "kd:h").ai?.sourceUrl == "https://blackboard.durham.ac.uk/handbook")
    }
    @Test func doneFromDoneAt() {
        let i = one(build(keyDates: [keyDate("k", "2026-11-13", done: "2026-11-12T09:00:00Z")]), "kd:k")
        #expect(i.done && i.doneVia == .dashboard)
    }
    @Test func foldsIntoItsAssignment() {
        let items = build(assignments: [
            assignment("dated", "Formative Essay due 24th November 2026 by 2pm", due: "2026-11-24T14:00:00Z"),
            assignment("undated", "Formative Discussion Post I"),
        ], keyDates: [
            keyDate("dup1", "2026-11-23", title: "Essay", assignment: "dated", done: "2026-11-01T00:00:00Z"),
            keyDate("dup2", "2026-11-13", dueAt: "2026-11-13T12:00:00Z", assignment: "undated"),
            keyDate("dup3", "2026-11-20", status: "dismissed", assignment: "undated"),
        ])
        #expect(keys(items) == ["bba:dated", "bba:undated"])
        let dated = one(items, "bba:dated"), undated = one(items, "bba:undated")
        #expect(dated.dueOn == "2026-11-24" && dated.dueAt == "2026-11-24T14:00:00Z" && !dated.done && dated.ai == nil)
        #expect(dated.dueFromKeyDateId == nil)
        #expect(undated.dueOn == "2026-11-13" && undated.dueAt == "2026-11-13T12:00:00Z")
        #expect(undated.dueFromKeyDateId == "dup2" && undated.ai == nil)
    }
    @Test func unloadedAssignment() {
        let items = build(keyDates: [keyDate("orphan", "2026-11-20", status: "confirmed", assignment: "not-loaded")])
        #expect(keys(items) == ["kd:orphan"])
        #expect(items[0].source == .keyDate && items[0].dueOn == "2026-11-20" && items[0].keyDateId == "orphan")
    }
    @Test func removedAssignment() {
        let items = build(assignments: [assignment("gone", "Formative Discussion Post I", removed: "2026-11-11T00:00:00Z")],
                          keyDates: [keyDate("kd-gone", "2026-11-13", assignment: "gone")])
        #expect(keys(items) == ["kd:kd-gone"])
    }
    @Test func liveAssignment() {
        let items = build(assignments: [assignment("live", "Formative Discussion Post I")],
                          keyDates: [keyDate("kd-live", "2026-11-13", assignment: "live")])
        #expect(keys(items) == ["bba:live"])
        #expect(items[0].dueOn == "2026-11-13" && items[0].dueFromKeyDateId == "kd-live")
    }
}

struct WorkStaleTimeTests {
    /// Edited from 11 Nov 14:00 to 26 Nov, with the old instant still stored.
    private var stale: BbKeyDate { keyDate("moved", "2026-11-26", dueAt: "2026-11-11T14:00:00Z", status: "confirmed") }

    @Test func trustsTheDay() {
        let items = build(keyDates: [stale])
        let item = one(items, "kd:moved")
        #expect(item.dueOn == "2026-11-26" && item.dueAt == nil)
        #expect(!WorkLogic.isPastDue(item, now: now))
        #expect(keys(WorkLogic.lists(items, now: now).upcoming) == ["kd:moved"])
        #expect(WorkLogic.dueInstant(item) == at("2026-11-27T00:00:00Z"))
    }
    @Test func dueInstant() {
        #expect(WorkLogic.dueInstant(dueOn: "2026-11-26", dueAt: "2026-11-11T14:00:00Z") == at("2026-11-27T00:00:00Z"))
        #expect(WorkLogic.dueInstant(dueOn: "2026-11-26", dueAt: "2026-11-26T14:00:00Z") == at("2026-11-26T14:00:00Z"))
        #expect(WorkLogic.dueInstant(dueOn: "2026-10-21", dueAt: "2026-10-20T23:30:00Z") == at("2026-10-20T23:30:00Z"))
    }
    @Test func foldedStaleTime() {
        var kd = stale
        kd.assignmentId = "undated"
        let i = one(build(assignments: [assignment("undated", "Formative Discussion Post I")], keyDates: [kd]), "bba:undated")
        #expect(i.dueOn == "2026-11-26" && i.dueAt == nil && i.dueFromKeyDateId == "moved")
    }
}

struct WorkSessionTests {
    @Test func prepItems() {
        let a = session("a", "2026-11-13T10:00:00Z")
        let b = session("b", "2026-11-10T10:00:00Z", prepDone: true, status: .green)
        let uncoded = session("u", "2026-11-13T10:00:00Z", code: nil)
        let google = session("gcal:x", "2026-11-13T10:00:00Z", source: .calendar)
        let items = build(sessions: [a, b, uncoded, google])
        #expect(keys(items) == ["prep:a", "prep:b"])
        let i = one(items, "prep:a")
        #expect(i.source == .prep && i.category == .lecturePrep && i.moduleCode == "GEOG1081")
        #expect(i.courseName == "Physical Geography" && i.title == "Physical Geography - Lecture")
        #expect(i.dueOn == "2026-11-13" && i.dueAt == a.start && !i.done && i.session == a)
        #expect(one(items, "prep:b").done && one(items, "prep:b").doneVia == .dashboard)
    }
    @Test func testSessions() {
        let test = session("t", "2026-12-02T10:00:00Z", end: "2026-12-02T11:00:00Z", code: "GEOG1222",
                           name: "Geographic Research", type: "Test")
        let during = at("2026-12-02T10:30:00Z"), after = at("2026-12-02T11:00:01Z")
        let before = build(sessions: [test], at: during)
        #expect(keys(before) == ["test:t"])
        #expect(before[0].source == .session && before[0].category == .test && !before[0].done)
        #expect(before[0].courseName == "Geographic Research")
        #expect(WorkLogic.lists(before, now: during).upcoming.count == 1)
        let ended = build(sessions: [test], at: after)
        #expect(ended[0].done && ended[0].doneVia == .session)
        #expect(WorkLogic.lists(ended, now: after).completed.count == 1)
    }
}

struct WorkSetForSessionTests {
    private let lecture = session("lec", "2026-11-16T10:00:00Z")
    private let tutorial = session("tu", "2026-11-16T14:00:00Z", type: "Tutorial")
    private let nextLecture = session("next", "2026-11-23T10:00:00Z")
    private let readings = keyDate("read", "2026-11-16", title: "Read essential readings for lecture",
                                   category: "session_task", forType: "lecture")

    @Test func foldsIntoTheLecture() {
        let items = build(keyDates: [readings], sessions: [lecture, nextLecture])
        #expect(!keys(items).contains { $0.hasPrefix("kd:") })
        #expect(one(items, "prep:lec").setWork == [.init(
            keyDateId: "read", title: "Read essential readings for lecture", category: .sessionTask, status: "suggested",
            from: .content, quote: readings.quote)])
        #expect(one(items, "prep:next").setWork.isEmpty)
    }
    @Test func picksTheNamedType() {
        let task = keyDate("tut", "2026-11-16", category: "tutorial", forType: "Tutorials", status: "confirmed")
        let items = build(keyDates: [task], sessions: [lecture, tutorial])
        #expect(one(items, "prep:tu").setWork.map(\.keyDateId) == ["tut"])
        #expect(one(items, "prep:lec").setWork.isEmpty)
    }
    @Test func fallsBackToTheFirst() {
        let task = keyDate("w", "2026-11-16", category: "session_task", forType: "workshop")
        let items = build(keyDates: [task], sessions: [tutorial, lecture])
        #expect(one(items, "prep:lec").setWork.map(\.keyDateId) == ["w"])
    }
    @Test func rowWithoutASession() {
        let items = build(keyDates: [readings], sessions: [nextLecture])
        #expect(keys(items).contains("kd:read"))
        #expect(one(items, "prep:next").setWork.isEmpty)
    }
    @Test func doesNotFoldOthers() {
        let items = build(keyDates: [
            keyDate("dl", "2026-11-16"), keyDate("gone", "2026-11-16", category: "session_task", status: "dismissed"),
            keyDate("om", "2026-11-16", category: "session_task", course: "c1061"),
        ], sessions: [lecture])
        #expect(keys(items).filter { $0.hasPrefix("kd:") }.sorted() == ["kd:dl", "kd:om"])
        #expect(one(items, "prep:lec").setWork.isEmpty)
    }
    @Test func neverMakesASessionOverdue() {
        let later = at("2026-11-17T08:00:00Z")
        let with = WorkLogic.lists(build(keyDates: [readings], sessions: [lecture]), now: later)
        let without = WorkLogic.lists(build(sessions: [lecture]), now: later)
        #expect(keys(with.pastDue) == keys(without.pastDue))
        #expect(keys(with.upcoming) == keys(without.upcoming))
    }
    @Test func filterSeesSetWork() {
        let items = build(keyDates: [readings], sessions: [lecture, nextLecture])
        func filtered(_ c: WorkLogic.Category) -> [String] { keys(WorkLogic.apply(.init(categories: [c]), to: items)) }
        #expect(filtered(.sessionTask) == ["prep:lec"])
        #expect(filtered(.lecturePrep) == ["prep:lec", "prep:next"])
        #expect(filtered(.tutorial) == [])
        #expect(WorkLogic.categories(of: one(items, "prep:lec")) == [.lecturePrep, .sessionTask])
    }
}

struct WorkAnnotationTests {
    private func ann(_ id: String, _ day: String, title: String = "Formative Discussion Post I", category: String = "formative",
                     course: String = "c1081", forType: String? = nil, status: String = "suggested", assignment: String? = nil,
                     done: String? = nil) -> BbKeyDate {
        keyDate(id, day, title: title, category: category, course: course, announcement: "an-\(id)", content: nil,
                forType: forType, quote: "Reminder: due Friday", status: status, assignment: assignment, done: done)
    }

    @Test func foldsIntoTheContentDate() {
        let items = build(keyDates: [ann("a1", "2026-11-13"), keyDate("k1", "2026-11-13")], announcementUrls: ["an-a1": "https://bb/an"])
        #expect(keys(items) == ["kd:k1"])
        #expect(items[0].ai?.from == .content)
        #expect(items[0].notes == [.init(keyDateId: "a1", title: "Formative Discussion Post I", quote: "Reminder: due Friday",
                                         sourceUrl: "https://bb/an", status: "suggested")])
    }
    @Test func attachesToAnAssignment() {
        let items = build(assignments: [assignment("a", "Formative Essay", due: "2026-11-13T12:00:00Z", formative: true)],
                          keyDates: [ann("a1", "2026-11-13")])
        #expect(keys(items) == ["bba:a"])
        #expect(items[0].notes.map(\.keyDateId) == ["a1"])
    }
    @Test func notesAFoldByAssignmentId() {
        let items = build(assignments: [assignment("a", "Essay")], keyDates: [ann("a1", "2026-11-20", assignment: "a")])
        #expect(keys(items) == ["bba:a"])
        #expect(items[0].notes.map(\.keyDateId) == ["a1"])
    }
    @Test func rowWhenNothingMatches() {
        let items = build(keyDates: [ann("a1", "2026-11-13")])
        #expect(keys(items) == ["kd:a1"])
        #expect(items[0].ai?.from == .announcement && items[0].notes.isEmpty)
    }
    @Test func rowWhenDifferent() {
        let items = build(keyDates: [keyDate("k1", "2026-11-13"), ann("a1", "2026-11-14"), ann("a2", "2026-11-13", category: "summative"),
                                     ann("a3", "2026-11-13", course: "c1061")])
        #expect(keys(items).sorted() == ["kd:a1", "kd:a2", "kd:a3", "kd:k1"])
    }
    @Test func otherIsCompatible() {
        #expect(keys(build(keyDates: [keyDate("k1", "2026-11-13"), ann("a1", "2026-11-13", category: "other")])) == ["kd:k1"])
    }
    @Test func dismissedLeavesNoNote() {
        let items = build(keyDates: [keyDate("k1", "2026-11-13"), ann("a1", "2026-11-13", status: "dismissed")])
        #expect(one(items, "kd:k1").notes.isEmpty)
    }
    @Test func sessionWorkKeepsItsSource() {
        let items = build(keyDates: [ann("a1", "2026-11-13", category: "session_task")], sessions: [session("s", "2026-11-13T10:00:00Z")])
        #expect(one(items, "prep:s").setWork.first?.from == .announcement)
    }
    @Test func dropsStaleAnnouncements() {
        let items = build(keyDates: [ann("old", "2026-11-11"), ann("today", "2026-11-12"), ann("next", "2026-11-20")])
        #expect(keys(items).sorted() == ["kd:next", "kd:today"])
    }
    @Test func keepsOtherPastDates() {
        let items = build(keyDates: [
            ann("confirmed", "2026-11-01", status: "confirmed"), ann("done", "2026-11-02", done: "2026-11-02T09:00:00Z"),
            keyDate("content", "2026-11-03", title: "From content", content: "c1"),
            keyDate("handbook", "2026-11-04", title: "From a handbook", content: nil, document: "d1"),
        ])
        #expect(keys(items).sorted() == ["kd:confirmed", "kd:content", "kd:done", "kd:handbook"])
    }
    @Test func noStaleNoteOnAPastSession() {
        let items = build(keyDates: [ann("bring", "2026-11-10", category: "session_task", forType: "lecture")],
                          sessions: [session("s", "2026-11-10T10:00:00Z")])
        #expect(!items.contains { !$0.setWork.isEmpty })
        #expect(!keys(items).contains("kd:bring"))
    }
}

struct WorkListTests {
    @Test func londonMidnightBst() {
        let items = build(keyDates: [keyDate("bst", "2026-10-24")])
        #expect(WorkLogic.lists(items, now: at("2026-10-24T22:59:59Z")).upcoming.count == 1)
        #expect(WorkLogic.lists(items, now: at("2026-10-24T23:00:00Z")).pastDue.count == 1)
    }
    @Test func londonMidnightGmt() {
        let items = build(keyDates: [keyDate("gmt", "2026-11-24")])
        #expect(WorkLogic.lists(items, now: at("2026-11-24T23:59:59Z")).upcoming.count == 1)
        #expect(WorkLogic.lists(items, now: at("2026-11-25T00:00:00Z")).pastDue.count == 1)
    }
    @Test func timedDue() {
        let items = build(assignments: [
            assignment("gmt", "Formative Essay due 24th November 2026 by 2pm", due: "2026-11-24T14:00:00Z"),
            assignment("bst", "Formative Discussion Post", due: "2026-10-20T13:00:00Z"),
        ])
        #expect(!WorkLogic.isPastDue(one(items, "bba:gmt"), now: at("2026-11-24T14:00:00Z")))
        #expect(WorkLogic.isPastDue(one(items, "bba:gmt"), now: at("2026-11-24T14:00:01Z")))
        #expect(!WorkLogic.isPastDue(one(items, "bba:bst"), now: at("2026-10-20T12:59:59Z")))
        #expect(WorkLogic.isPastDue(one(items, "bba:bst"), now: at("2026-10-20T13:00:01Z")))
    }
    @Test func sortOrder() {
        let items = build(assignments: [
            assignment("undated", "Undated"), assignment("nov24", "Nov 24 2pm", due: "2026-11-24T14:00:00Z"),
            assignment("old1", "Old 1", due: "2026-10-01T12:00:00Z"), assignment("old2", "Old 2", due: "2026-11-01T12:00:00Z"),
            assignment("done1", "Done 1", due: "2026-10-05T12:00:00Z", status: "graded"),
            assignment("done2", "Done 2", due: "2026-11-05T12:00:00Z", status: "submitted"),
            assignment("doneUndated", "Done undated", status: "graded"),
        ], keyDates: [keyDate("nov24day", "2026-11-24"), keyDate("nov13", "2026-11-13")])
        let lists = WorkLogic.lists(items, now: now)
        #expect(keys(lists.upcoming) == ["kd:nov13", "bba:nov24", "kd:nov24day", "bba:undated"])
        #expect(keys(lists.pastDue) == ["bba:old1", "bba:old2"])
        #expect(keys(lists[.completed]) == ["bba:done2", "bba:done1", "bba:doneUndated"])
    }
    @Test func prepFollowsAssignmentLists() {
        let sessions = [
            session("a", "2026-11-12T09:00:00Z"), session("b", "2026-11-12T08:00:00Z", end: "2026-11-12T09:00:00Z"),
            session("c", "2026-11-11T08:00:00Z", prepDone: true, status: .green),
            session("d", "2026-11-20T08:00:00Z", prepDone: true, status: .green),
            session("e", "2026-11-19T08:00:00Z", status: .amber),
        ]
        let lists = WorkLogic.lists(build(sessions: sessions), now: now)
        let expected = SessionLogic.assignmentLists(sessions, now: now)
        #expect(lists.upcoming.map { $0.session?.uid } == expected.upcoming.map(\.uid))
        #expect(lists.pastDue.map { $0.session?.uid } == expected.pastDue.map(\.uid))
        #expect(lists.completed.map { $0.session?.uid } == expected.completed.map(\.uid))
    }

    private var filterItems: [WorkLogic.WorkItem] {
        build(assignments: [assignment("f", "Formative Essay"), assignment("s", "Summative Essay", course: "c1061"),
                            assignment("q", "Recognising Plagiarism Quiz", course: "corg")],
              sessions: [session("x", "2026-11-13T10:00:00Z")])
    }
    @Test func filters() {
        #expect(WorkLogic.apply(.init(), to: filterItems).count == 4)
        #expect(keys(WorkLogic.apply(.init(categories: [.summative, .test]), to: filterItems)) == ["bba:s", "bba:q"])
        #expect(WorkLogic.apply(.init(categories: [.lecturePrep]), to: filterItems).map(\.category) == [.lecturePrep])
        #expect(WorkLogic.apply(.init(categories: []), to: filterItems).isEmpty)
        #expect(WorkLogic.apply(.init(modules: ["GEOG1081"]), to: filterItems).map(\.moduleCode) == ["GEOG1081", "GEOG1081"])
        #expect(keys(WorkLogic.apply(.init(categories: [.formative, .summative], modules: ["GEOG1061"]), to: filterItems)) == ["bba:s"])
    }
    @Test func dueWithinAWeek() {
        let items = build(assignments: [
            assignment("laterToday", "Later today", due: "2026-11-12T16:00:00Z"),
            assignment("earlierToday", "Earlier today", due: "2026-11-12T09:00:00Z"),
            assignment("day7", "Day 7", due: "2026-11-18T14:00:00Z"), assignment("day8", "Day 8", due: "2026-11-19T09:00:00Z"),
            assignment("yesterday", "Yesterday", due: "2026-11-11T09:00:00Z"),
            assignment("done", "Done", due: "2026-11-13T09:00:00Z", status: "submitted"), assignment("undated", "Undated"),
        ], keyDates: [keyDate("tomorrow", "2026-11-13")])
        #expect(keys(WorkLogic.dueWithin(items, now: now, days: 7)) == ["bba:laterToday", "kd:tomorrow", "bba:day7"])
    }
    @Test func fromRows() {
        let items = WorkLogic.items(
            courses: courses, assignments: [], keyDates: [keyDate("s", "2026-11-13")],
            contents: [BbContent(id: "content-1", url: "https://bb/c1")],
            sessions: [TimetableSession(uid: "a", title: "t", moduleCode: "GEOG1081", moduleName: "P", type: "Lecture",
                                        start: "2026-11-13T10:00:00Z"),
                       TimetableSession(uid: "old", title: "t", moduleCode: "GEOG1081", moduleName: "P", type: "Lecture",
                                        start: "2026-09-01T10:00:00Z")],
            states: [LectureSession(prepDoneAt: "2026-11-11T00:00:00Z", title: "t", uid: "a")], now: now)
        #expect(keys(items) == ["kd:s", "prep:a"])
        #expect(items[0].url == "https://bb/c1")
        #expect(items[1].done)
    }
}

struct SyncStatusTests {
    private func run(_ id: String, _ finished: String, _ ok: Bool) -> BbSyncRun {
        BbSyncRun(id: id, counts: ok ? ["content": 210] : [:], error: ok ? nil : "login_required", finishedAt: finished, ok: ok,
                  startedAt: finished, trigger: "daily")
    }
    @Test func never() {
        #expect(WorkLogic.syncStatus([], now: now) == .init(state: .never))
    }
    @Test func freshThenStale() {
        #expect(WorkLogic.syncStatus([run("a", "2026-11-10T10:00:01Z", true)], now: now).state == .fresh)
        let stale = WorkLogic.syncStatus([run("a", "2026-11-10T09:59:59Z", true)], now: now)
        #expect(stale.state == .stale && stale.lastOkAt == "2026-11-10T09:59:59Z" && stale.counts == ["content": 210])
    }
    @Test func failed() {
        let s = WorkLogic.syncStatus([run("ok", "2026-11-12T08:00:00Z", true), run("bad", "2026-11-12T09:00:00Z", false)], now: now)
        #expect(s.state == .failed && s.lastOkAt == "2026-11-12T08:00:00Z" && s.lastRun?.id == "bad")
        let only = WorkLogic.syncStatus([run("bad", "2026-11-12T09:00:00Z", false)], now: now)
        #expect(only.state == .failed && only.lastOkAt == nil)
    }
}
