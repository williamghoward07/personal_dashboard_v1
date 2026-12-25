import Foundation
import Testing
@testable import StudyKit

private func session(_ uid: String = "u1", code: String? = "GEOG1081", name: String = "Physical Geography",
                     start: String = "2026-10-19T16:00:00.000Z", end: String? = "2026-10-19T17:00:00.000Z") -> TimetableSession {
    TimetableSession(uid: uid, title: "GEOG1081: Physical Geography - Lecture", moduleCode: code, moduleName: name,
                     type: "Lecture", start: start, end: end, location: "W103")
}
private func link(_ uid: String?, done: String? = nil) -> WorkspaceLink {
    WorkspaceLink(completedAt: done, sessionUid: uid, title: "R", url: "https://example.org", workspaceId: "w")
}
private func task(_ uid: String, _ phase: String, done: String? = nil) -> SessionTask {
    SessionTask(doneAt: done, phase: phase, sessionUid: uid, title: "T")
}
private func state(_ uid: String, prep: String? = nil, notes: String? = nil, note: String? = nil, tracked: Bool = false) -> LectureSession {
    LectureSession(note: note, notesDoneAt: notes, prepDoneAt: prep, title: "S", tracked: tracked, uid: uid)
}
private func count(_ done: Int, _ total: Int) -> SessionLogic.Count { .init(done: done, total: total) }
private let distantNow = at("2026-10-01T00:00:00Z")

struct SessionTitleTests {
    private func title(_ s: String) -> SessionLogic.Title { SessionLogic.parseSessionTitle(s) }

    @Test func splitsCodeModuleAndType() {
        #expect(title("GEOG1081: Physical Geography - Lecture") == .init(moduleCode: "GEOG1081", moduleName: "Physical Geography", type: "Lecture"))
        #expect(title("GEOG1241: Geographies of Crisis - Online Session") == .init(moduleCode: "GEOG1241", moduleName: "Geographies of Crisis", type: "Online Session"))
    }
    @Test func splitsOnTheLastDash() {
        #expect(title("GEOG1222: Introduction to Geographical Research (BA) - Lecture").moduleName == "Introduction to Geographical Research (BA)")
        let t = title("GEOG2001: Nature - Society Relations - Seminar")
        #expect(t.moduleName == "Nature - Society Relations")
        #expect(t.type == "Seminar")
    }
    @Test func collapsesTheRepeatedName() {
        #expect(title("University College UG Welcome Talks: University College UG Welcome Talks - Induction Event")
                == .init(moduleCode: nil, moduleName: "University College UG Welcome Talks", type: "Induction Event"))
    }
    @Test func keepsUnparseableTitles() {
        #expect(title("Freshers fair") == .init(moduleCode: nil, moduleName: "Freshers fair", type: "Session"))
    }
}

struct SessionStatusTests {
    @Test func prepStatus() {
        #expect(SessionLogic.prepStatus(count(0, 0), prepDone: false) == .red)
        #expect(SessionLogic.prepStatus(count(1, 3), prepDone: false) == .amber)
        #expect(SessionLogic.prepStatus(count(0, 2), prepDone: false) == .amber)
    }
    @Test func amberUntilMarkedDone() {
        #expect(SessionLogic.prepStatus(count(2, 2), prepDone: false) == .amber)
        #expect(SessionLogic.prepStatus(count(2, 2), prepDone: true) == .green)
    }
    @Test func greenWhenHandedIn() {
        #expect(SessionLogic.prepStatus(count(0, 0), prepDone: true) == .green)
        #expect(SessionLogic.prepStatus(count(0, 1), prepDone: true) == .green)
    }

    private func post(_ c: SessionLogic.Count, _ notes: Bool, _ prep: Bool, _ ended: Bool) -> SessionLogic.PostStatus {
        SessionLogic.postStatus(c, notesDone: notes, prepDone: prep, ended: ended)
    }
    @Test func pendingUntilHandedIn() {
        #expect(post(count(0, 0), false, false, true) == .pending)
        #expect(post(count(1, 2), true, false, true) == .pending)
    }
    @Test func noFollowUpGoesGreenAfterTheSession() {
        #expect(post(count(0, 0), false, true, false) == .pending)
        #expect(post(count(0, 0), false, true, true) == .green)
    }
    @Test func conceptsOutstanding() {
        #expect(post(count(1, 2), false, true, true) == .amber)
        #expect(post(count(2, 2), false, true, true) == .green)
        #expect(post(count(0, 2), true, true, true) == .green)
        #expect(post(count(0, 0), true, true, false) == .green)
    }

    @Test func overdueOnlyForEndedSessions() {
        let after = at("2026-10-20T00:00:00Z"), before = at("2026-10-19T10:00:00Z")
        func join(_ now: Date, notes: String? = nil, prep: String? = nil) -> SessionWithPrep {
            SessionLogic.withPrep([session()], readings: [:], states: ["u1": state("u1", prep: prep, notes: notes)],
                                  workspaceByCode: [:], now: now)[0]
        }
        #expect(!SessionLogic.isOverdue(join(before), now: before))
        #expect(SessionLogic.isOverdue(join(after), now: after))
        #expect(SessionLogic.isOverdue(join(after, notes: "2026-10-19T18:00:00Z"), now: after))
        #expect(!SessionLogic.isOverdue(join(after, prep: "2026-10-19T09:00:00Z"), now: after))
    }
}

struct SessionJoinTests {
    @Test func countsReadingsAndJoinsStateAndWorkspace() {
        let readings = SessionLogic.countReadings([link("u1", done: "2026-10-18T10:00:00Z"), link("u1"), link(nil)])
        #expect(readings["u1"] == count(1, 2))
        let j = SessionLogic.withPrep([session()], readings: readings,
                                      states: ["u1": state("u1", notes: "2026-10-19T18:00:00Z", note: "ok")],
                                      workspaceByCode: ["GEOG1081": "ws1"], now: distantNow)[0]
        #expect(j.status == .amber)
        #expect(j.postStatus == .pending)
        #expect(j.notesDone)
        #expect(j.note == "ok")
        #expect(j.workspaceId == "ws1")
        #expect(j.source == .timetable)
        #expect(j.tracked)
    }
    @Test func countsPrepTasksAndConcepts() {
        let tasks = SessionLogic.countTasks([task("u1", "prep", done: "2026-10-18T10:00:00Z"), task("u1", "post"), task("u2", "prep")])
        #expect(tasks["u1"] == .init(prep: count(1, 1), post: count(0, 1)))
        let j = SessionLogic.withPrep([session()], readings: ["u1": count(0, 1)], tasks: tasks,
                                      states: ["u1": state("u1", prep: "2026-10-19T09:00:00Z")],
                                      workspaceByCode: [:], now: at("2026-10-20T00:00:00Z"))[0]
        #expect(j.status == .green)
        #expect(j.postStatus == .amber)
    }
    @Test func rowsJoinAsTheServerDoes() {
        let j = SessionLogic.withPrep(
            [session(), session("u2", code: "GEOG1241")], links: [link("u1"), link(nil)], states: [state("u1", note: "n")],
            tasks: [task("u2", "prep")],
            workspaces: [Workspace(id: "a", archivedAt: "2026-01-01T00:00:00Z", moduleCode: "GEOG1081", title: "Old"),
                         Workspace(id: "b", moduleCode: "GEOG1241", title: "Crisis")],
            now: distantNow)
        #expect(j.map(\.status) == [.amber, .amber])
        #expect(j.map(\.workspaceId) == [nil, "b"])
        #expect(j[0].readings == count(0, 1))
        #expect(j[0].note == "n")
    }
    @Test func decodesTheServerShape() throws {
        let json = """
        {"sessions":[{"uid":"a","title":"T","moduleCode":null,"moduleName":"M","type":"Lecture","start":"2026-10-19T16:00:00.000Z",
        "end":null,"location":null,"source":"timetable","tracked":true,"readings":{"done":1,"total":2},
        "tasks":{"prep":{"done":0,"total":0},"post":{"done":0,"total":0}},"prepDone":false,"prepDoneAt":null,"notesDone":false,
        "note":null,"status":"amber","postStatus":"pending","workspaceId":null,"extra":1}]}
        """
        struct Reply: Decodable { var sessions: [SessionWithPrep] }
        let s = try JSONDecoder().decode(Reply.self, from: Data(json.utf8)).sessions[0]
        #expect(s.readings == count(1, 2))
        #expect(s.status == .amber)
        #expect(try JSONDecoder().decode(TimetableSession.self, from: JSONEncoder().encode(s)) == s.session)
    }
}

struct TrackedEventTests {
    private let event = CalendarEvent(id: "abc", title: "Academic advisor", allDay: false,
                                      start: "2026-10-19T10:00:00Z", end: "2026-10-19T10:30:00Z")

    @Test func onlyTrackedGcalRows() {
        let rows = [state(SessionLogic.calendarEventUid("abc"), tracked: true), state(SessionLogic.calendarEventUid("off")),
                    state("ics-1", tracked: true)]
        #expect(SessionLogic.trackedPrep(rows, tasks: [:]).map(\.uid) == ["gcal:abc"])
    }
    @Test func buildsASessionFromTheEvent() {
        let now = at("2026-10-19T09:00:00Z")
        let none = SessionLogic.calendarEventSession(event, prep: nil, now: now)
        #expect(none.uid == "gcal:abc")
        #expect(none.source == .calendar)
        #expect(!none.tracked)
        #expect(none.moduleName == "Academic advisor")
        #expect(none.moduleCode == nil)
        var prep = SessionLogic.TrackedPrep(uid: "gcal:abc", tasks: .init(prep: count(1, 1)), prepDone: true)
        let done = SessionLogic.calendarEventSession(event, prep: prep, now: now)
        #expect(done.tracked && done.status == .green && done.postStatus == .pending)
        prep.prepDone = false
        #expect(SessionLogic.calendarEventSession(event, prep: prep, now: now).status == .amber)
    }
    @Test func fromRows() {
        let s = SessionLogic.calendarEventSession(event, states: [state("gcal:abc", prep: "2026-10-19T08:00:00Z", tracked: true)],
                                                  tasks: [], now: distantNow)
        #expect(s.tracked && s.prepDone)
    }
}

struct SessionGroupingTests {
    @Test func groupsByModule() {
        let groups = SessionLogic.groupByModule([
            session("b", code: "GEOG1241", name: "Geographies of Crisis"), session("a2", start: "2026-10-21T10:00:00.000Z"),
            session("a1"), session("x", code: nil),
        ])
        #expect(groups.map(\.code) == ["GEOG1081", "GEOG1241"])
        #expect(groups[0].sessions.map(\.uid) == ["a1", "a2"])
    }
    @Test func splitsByEndTime() {
        let (up, past) = SessionLogic.splitByTime([
            session("now"), session("later", start: "2026-10-21T10:00:00.000Z", end: "2026-10-21T11:00:00.000Z"),
            session("old", start: "2026-10-12T10:00:00.000Z", end: "2026-10-12T11:00:00.000Z"),
            session("older", start: "2026-10-05T10:00:00.000Z", end: "2026-10-05T11:00:00.000Z"),
        ], now: at("2026-10-19T16:30:00Z"))
        #expect(up.map(\.uid) == ["now", "later"])
        #expect(past.map(\.uid) == ["old", "older"])
    }
    @Test func countsStatuses() {
        let list = [SessionLogic.PrepStatus.red, .green, .red].map { SessionWithPrep(session(), status: $0) }
        #expect(SessionLogic.countByStatus(list) == [.red: 2, .amber: 0, .green: 1])
    }

    private var lists: SessionLogic.AssignmentLists {
        func row(_ uid: String, _ start: String, _ done: Bool, code: String? = "GEOG1081") -> SessionWithPrep {
            SessionWithPrep(session(uid, code: code, start: start, end: start.replacingOccurrences(of: "T10", with: "T11")), prepDone: done)
        }
        return SessionLogic.assignmentLists([
            row("past-open", "2026-10-20T10:00:00.000Z", false), row("past-done", "2026-10-22T10:00:00.000Z", true),
            row("future-done", "2026-10-28T10:00:00.000Z", true), row("future-open-late", "2026-10-30T10:00:00.000Z", false),
            row("future-open", "2026-10-27T10:00:00.000Z", false), row("uncoded", "2026-10-21T10:00:00.000Z", false, code: nil),
        ], now: at("2026-10-26T12:00:00Z"))
    }
    @Test func assignmentOrder() {
        #expect(lists.upcoming.map(\.uid) == ["future-open", "future-open-late"])
        #expect(lists.pastDue.map(\.uid) == ["past-open"])
        #expect(lists[.completed].map(\.uid) == ["future-done", "past-done"])
    }
    @Test func historyIncludesHandedInFutureSessions() {
        #expect(lists.history.map(\.uid) == ["future-done", "past-done", "past-open"])
    }
    @Test func formats() {
        let s = session(start: "2026-09-21T15:00:00.000Z", end: "2026-09-21T16:00:00.000Z")
        #expect(SessionLogic.meta(s) == "Mon 21 Sept · 16:00–17:00 · W103")
        #expect(SessionLogic.postAccent(.pending) == "neutral")
        #expect(SessionLogic.postAccent(.red) == "crimson")
        #expect(SessionLogic.prepLabel(.amber) == "Not handed in")
    }
}
