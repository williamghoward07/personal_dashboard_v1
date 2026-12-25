import Testing
@testable import StudyKit

private func session(_ uid: String = "u1", type: String = "Test", start: String = "2026-12-02T13:00:00.000Z",
                     end: String = "2026-12-02T14:00:00.000Z") -> TimetableSession {
    TimetableSession(uid: uid, title: "GEOG1222: Introduction to Geographical Research (BA) - Test", moduleCode: "GEOG1222",
                     moduleName: "Introduction to Geographical Research (BA)", type: type, start: start, end: end, location: "TLC042")
}
private func event(_ title: String, _ start: String, id: String? = nil, allDay: Bool = false, end: String? = nil) -> CalendarEvent {
    CalendarEvent(id: id ?? title, title: title, allDay: allDay, start: start, end: end)
}

struct TestsLogicTests {
    @Test func timetableTypes() {
        #expect(TestsLogic.isTimetableTest(type: "Test"))
        #expect(TestsLogic.isTimetableTest(type: "Examination"))
        #expect(!TestsLogic.isTimetableTest(type: "Lecture"))
        #expect(!TestsLogic.isTimetableTest(type: "Induction Event"))
    }
    @Test func findsTestsInGoogleTitles() {
        #expect(TestsLogic.isTestEventTitle("GEOG1222/1232 – Summative In-Person E-test (25%)"))
        #expect(TestsLogic.isTestEventTitle("Main exam period (2026/27)"))
        #expect(TestsLogic.isTestEventTitle("Stats midterm"))
    }
    @Test func skipsMentions() {
        #expect(!TestsLogic.isTestEventTitle("CIS Pub Quiz"))
        #expect(!TestsLogic.isTestEventTitle("DUE 4pm – Critical Assessment of Methodology (group, 25%)"))
        #expect(!TestsLogic.isTestEventTitle("Academic Advising – Group Meeting 5 (Exams & Revision Tips)"))
        #expect(!TestsLogic.isTestEventTitle("Latest results"))
    }
    @Test func mergesBothSources() {
        let tests = TestsLogic.collectTests([session(), session("lec", type: "Lecture")], events: [
            event("GEOG1222/1232 – Summative In-Person E-test (25%)", "2026-12-02T13:00:00Z"),
            event("Main exam period (2026/27)", "2027-05-10", allDay: true),
            event("Mock exam", "2026-11-20T10:00:00Z", id: "mock"),
        ])
        #expect(tests.map(\.id) == ["gcal:mock", "u1", "gcal:Main exam period (2026/27)"])
        #expect(tests[1].source == .timetable)
        #expect(tests[1].moduleCode == "GEOG1222")
        #expect(tests[1].location == "TLC042")
    }
    @Test func splitsOnTheEndTime() {
        let tests = TestsLogic.collectTests([session(), session("old", start: "2026-10-01T09:00:00Z", end: "2026-10-01T10:00:00Z")],
                                            events: [event("Exam", "2026-11-01T09:00:00Z", id: "nov")])
        let (up, past) = TestsLogic.splitTests(tests, now: at("2026-12-02T13:30:00Z"))
        #expect(up.map(\.id) == ["u1"])
        #expect(past.map(\.id) == ["gcal:nov", "old"])
    }
    @Test func allDayLastsItsOwnDay() {
        let tests = TestsLogic.collectTests([TimetableSession](), events: [event("Exam day", "2026-12-02", allDay: true, end: "2026-12-03")])
        #expect(TestsLogic.splitTests(tests, now: at("2026-12-02T20:00:00Z")).upcoming.count == 1)
        #expect(TestsLogic.splitTests(tests, now: at("2026-12-03T01:00:00Z")).past.count == 1)
    }
    @Test func londonDaysAndLabels() {
        let now = at("2026-11-12T23:30:00Z")
        #expect(TestsLogic.daysUntil(start: "2026-11-13T09:00:00Z", allDay: false, now: now) == 1)
        #expect(TestsLogic.daysUntil(start: "2026-11-12", allDay: true, now: now) == 0)
        #expect([0, 1, 5, 20, 176].map(TestsLogic.countdownLabel) == ["Today", "Tomorrow", "In 5 days", "In 3 weeks", "In 6 months"])
    }
}
