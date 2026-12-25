import Foundation
import Testing
@testable import StudyKit

private func deadline(_ id: String = "bba:1", source: String = "assignment", due: String? = "2026-11-16") -> CalendarLogic.Deadline {
    .init(id: id, title: "Essay", source: source, dueOn: due)
}
private func block(_ id: String, _ start: Double, _ end: Double) -> CalendarLogic.Block {
    .init(id: id, startMinutes: start, endMinutes: end)
}

struct CalendarGroupingTests {
    @Test func deadlineOnItsDay() {
        let map = CalendarLogic.groupItemsByDate(events: [], deadlines: [deadline(due: "2026-07-16")])
        #expect(map["2026-07-16"] == [.deadline(deadline(due: "2026-07-16"))])
        #expect(map["2026-07-15"] == nil)
    }
    @Test func onlyStandaloneDeadlines() {
        let map = CalendarLogic.groupItemsByDate(events: [], deadlines: [
            deadline("kd:1", source: "key_date"), deadline("prep:1", source: "prep"),
            deadline("test:1", source: "session"), deadline("bba:2", due: nil),
        ])
        #expect(map.values.flatMap { $0 }.map(\.id) == ["kd:1"])
        #expect(!deadline(source: "prep").isShown)
    }
    @Test func tasksAndNothing() {
        let task = CourseworkTask(id: "t1", dueDate: "2026-11-16", title: "Read")
        #expect(CalendarLogic.groupItemsByDate(events: [], tasks: [task])["2026-11-16"] == [.task(task)])
        #expect(CalendarLogic.groupItemsByDate(events: []).isEmpty)
    }
    @Test func spansAndBars() {
        let allDay = CalendarEvent(id: "a", title: "Trip", allDay: true, start: "2026-07-01", end: "2026-07-04")
        let midnight = CalendarEvent(id: "m", title: "Late", allDay: false, start: "2026-07-01T22:00:00+01:00", end: "2026-07-02T00:00:00+01:00")
        let overnight = CalendarEvent(id: "o", title: "Night", allDay: false, start: "2026-07-01T23:00:00+01:00", end: "2026-07-02T01:00:00+01:00")
        #expect(CalendarLogic.span(of: allDay).endKey == "2026-07-03")
        #expect(CalendarLogic.span(of: midnight).endKey == "2026-07-01")
        #expect(CalendarLogic.barSpans([allDay, midnight, overnight]).map(\.id) == ["a", "o"])
        let map = CalendarLogic.groupItemsByDate(events: [allDay, midnight, overnight])
        #expect(map["2026-07-01"]?.map(\.id) == ["a", "m", "o"])
        #expect(map["2026-07-02"]?.map(\.id) == ["a", "o"])
        #expect(map["2026-07-02"]?[1].start == nil)
        #expect(map["2026-07-01"]?.map(CalendarLogic.isBarRendered) == [true, false, true])
    }
    @Test func sessionsRoutinesAndActivities() {
        let tracked = CalendarEvent(id: "g", title: "Seminar", allDay: false, start: "2026-07-01T09:00:00Z", end: "2026-07-01T10:00:00Z")
        let routineEvent = CalendarEvent(id: "r-event", title: "Gym", allDay: false, start: "2026-07-01T07:00:00Z")
        let routine = RoutineInstance(id: "r", durationMinutes: 30, googleEventId: "r-event", routineName: "Gym", startAt: "2026-07-01T07:00:00Z")
        let map = CalendarLogic.groupItemsByDate(
            events: [tracked, routineEvent],
            activities: [.init(id: "act", activityType: "Run", occurredAt: "2026-07-01T06:00:00Z", durationMinutes: 25)],
            routineInstances: [routine],
            timetable: [.init(uid: "u", title: "Lecture: Rivers", start: "2026-07-01T08:00:00Z")],
            tracked: { $0.id == "g" ? .init(uid: "gcal:g", title: $0.title, start: $0.start, end: $0.end) : nil })
        let day = map["2026-07-01"] ?? []
        #expect(day.map(\.id) == ["act", "r", "u", "gcal:g"])
        #expect(day[0].title == "Run — 25m")
    }
    @Test func nextUpcoming() {
        #expect(CalendarLogic.nextUpcoming([String]()) { $0 } == nil)
        #expect(CalendarLogic.nextUpcoming(["2026-09-01", "2026-08-21", "2026-08-25"]) { $0 } == "2026-08-21")
        #expect(CalendarLogic.nextUpcoming(["2026-08-21T09:00:00.000Z", "2026-08-21"]) { $0 } == "2026-08-21")
    }
    @Test func codableEvent() throws {
        let json = #"{"id":"1","title":"T","allDay":true,"start":"2026-07-01","end":null}"#
        let e = try JSONDecoder().decode(CalendarEvent.self, from: Data(json.utf8))
        #expect(e.allDay && e.end == nil)
    }
    @Test func wording() {
        #expect(CalendarLogic.formatDayHeading("2026-11-16") == "Monday 16 November")
        #expect(CalendarLogic.formatSpanEnd("2026-09-07") == "7 Sept")
        #expect(CalendarLogic.formatTime("2026-07-01T09:05:00Z") == "10:05")
    }
}

struct CalendarGridTests {
    @Test func londonMinutes() {
        #expect(CalendarLogic.minutesSinceLondonMidnight("2026-01-15T09:30:00Z") == 570)
        #expect(CalendarLogic.minutesSinceLondonMidnight("2026-07-15T09:30:00Z") == 630)
        #expect(CalendarLogic.minutesSinceLondonMidnight("2026-01-15T23:59:00Z") <= 1440)
    }
    @Test func scrollAndPills() {
        #expect(CalendarLogic.defaultScrollMinutes(isToday: false, nowMinutes: 720) == 420)
        #expect(CalendarLogic.defaultScrollMinutes(isToday: true, nowMinutes: 600) == 480)
        #expect(CalendarLogic.defaultScrollMinutes(isToday: true, nowMinutes: 30) == 0)
        #expect([36.0, 72, 144].map { CalendarLogic.pillTitleLines(height: $0) } == [1, 3, 7])
        #expect(CalendarLogic.pillHeight(start: 600, end: 605, pointsPerMinute: 0.5) == CalendarLogic.minPillHeight)
        #expect(CalendarLogic.pillHeight(start: 600, end: 660, pointsPerMinute: 1.2) == 72)
        #expect(CalendarLogic.visualEndMinutes(start: 600, end: 615, pointsPerMinute: 0.5) == 640)
        #expect(CalendarLogic.visualEndMinutes(start: 600, end: 660, pointsPerMinute: 1.2) == 660)
    }
    @Test func timedRanges() {
        let r = CalendarLogic.timedRange(start: "2026-01-15T09:30:00Z", end: "2026-01-15T10:30:00Z")
        #expect(r == .init(startMinutes: 570, endMinutes: 630))
        #expect(CalendarLogic.timedRange(start: "2026-01-15T09:30:00Z", end: nil) == .init(startMinutes: 570, endMinutes: 600))
        #expect(CalendarLogic.timedRange(start: "2026-01-15T09:00:00Z", durationMinutes: 45) == .init(startMinutes: 540, endMinutes: 585))
        #expect(CalendarLogic.timedRange(start: "2026-01-15T23:50:00Z", end: "2026-01-16T00:10:00Z") == .init(startMinutes: 1430, endMinutes: 1440))
        #expect(CalendarLogic.timedRange(start: "2026-01-15T09:00:00Z", end: "2026-01-15T09:00:00Z") == .init(startMinutes: 540, endMinutes: 555))
        #expect(CalendarLogic.timedRange(of: .deadline(deadline())) == nil)
    }
    private func layout(_ blocks: [CalendarLogic.Block]) -> [String: [Int]] {
        Dictionary(uniqueKeysWithValues: CalendarLogic.layoutOverlappingBlocks(blocks).map { ($0.id, [$0.column, $0.columnCount]) })
    }
    @Test func overlaps() {
        #expect(layout([block("a", 60, 120)]) == ["a": [0, 1]])
        #expect(layout([block("a", 0, 60), block("b", 60, 120), block("c", 200, 260)]) == ["a": [0, 1], "b": [0, 1], "c": [0, 1]])
        #expect(layout([block("w", 570, 630), block("g", 600, 660)]) == ["w": [0, 2], "g": [1, 2]])
        #expect(layout([block("a", 0, 60), block("b", 30, 90), block("c", 60, 120)]) == ["a": [0, 2], "b": [1, 2], "c": [0, 2]])
        #expect(layout([block("a", 0, 90), block("b", 10, 100), block("c", 20, 110)]) == ["a": [0, 3], "b": [1, 3], "c": [2, 3]])
        #expect(layout([]).isEmpty)
    }
}
