import Foundation

/// A test or exam, picked out of the timetable or Google Calendar.
public struct TestEntry: Codable, Sendable, Hashable, Identifiable {
    /// The timetable UID, or the Google event id prefixed `gcal:`.
    public var id, title: String
    public var moduleCode: String?
    public var start: String
    public var end, location: String?
    public var allDay: Bool
    public var source: SessionLogic.Source
    public init(id: String, title: String, moduleCode: String? = nil, start: String, end: String? = nil,
                location: String? = nil, allDay: Bool = false, source: SessionLogic.Source) {
        self.id = id; self.title = title; self.moduleCode = moduleCode; self.start = start; self.end = end
        self.location = location; self.allDay = allDay; self.source = source
    }
}

/// Tests and exams; nothing is stored (lib/timetable/tests.ts).
public enum TestsLogic {
    private static let typeRe = JSRegex(#"\b(e-?tests?|tests?|exams?|examinations?|quiz(zes)?|viva|assessments?)\b"#, "i")
    // Google titles are free text, so quizzes and "assessment" are left out.
    private static let titleRe = JSRegex(#"\b(e-?tests?|tests?|exams?|examinations?|mid-?terms?|viva)\b"#, "i")
    private static let notATestRe = JSRegex(#"\b(revision|tips|briefing|feedback|prep(aration)?|results?|induction)\b"#, "i")

    public static func isTimetableTest(type: String) -> Bool { typeRe.test(type) }
    public static func isTestEventTitle(_ title: String) -> Bool { titleRe.test(title) && !notATestRe.test(title) }

    private static func ms(_ iso: String) -> Double { Instant.parse(iso)?.timeIntervalSince1970 ?? .nan }
    // An all-day start is a bare date; noon UTC sorts it on the right day either side of BST.
    private static func startTime(_ t: TestEntry) -> Double { ms(t.allDay ? "\(t.start)T12:00:00Z" : t.start) }

    /// Every test from both sources, in start order. A Google copy of a timetable test is dropped.
    public static func collectTests(_ sessions: [some TimetabledSession], events: [CalendarEvent]) -> [TestEntry] {
        let timetable = sessions.filter { isTimetableTest(type: $0.type) }.map {
            TestEntry(id: $0.uid, title: $0.moduleName, moduleCode: $0.moduleCode, start: $0.start, end: $0.end,
                      location: $0.location, source: .timetable)
        }
        let taken = Set(timetable.map { ms($0.start) })
        let calendar = events.filter { isTestEventTitle($0.title) && !taken.contains(ms($0.start)) }.map {
            TestEntry(id: SessionLogic.calendarEventUid($0.id), title: $0.title, start: $0.start, end: $0.end,
                      allDay: $0.allDay, source: .calendar)
        }
        return (timetable + calendar).stableSorted { compare(startTime($0), startTime($1)) }
    }

    /// Upcoming = not yet over (soonest first); past = over (most recent first).
    public static func splitTests(_ tests: [TestEntry], now: Date) -> (upcoming: [TestEntry], past: [TestEntry]) {
        var upcoming: [TestEntry] = [], past: [TestEntry] = []
        let t = now.timeIntervalSince1970
        for test in tests {
            let end = test.end.flatMap { $0.isEmpty ? nil : $0 }
            let over: Bool
            if test.allDay, let end { over = ms("\(end)T00:00:00Z") < t }
            else if test.allDay { over = startTime(test) + 12 * 3600 < t }
            else { over = ms(test.end ?? test.start) < t }
            if over { past.append(test) } else { upcoming.append(test) }
        }
        return (upcoming, past.reversed())
    }

    /// Whole London calendar days from `now` to the test's day: 0 = today.
    public static func daysUntil(start: String, allDay: Bool, now: Date) -> Int {
        let key = allDay ? String(start.prefix(10)) : (Instant.parse(start).map { LondonDay.key($0) } ?? "")
        return LondonDay.days(from: LondonDay.key(now), to: key)
    }
    public static func daysUntil(_ test: TestEntry, now: Date) -> Int { daysUntil(start: test.start, allDay: test.allDay, now: now) }

    /// "Today" / "Tomorrow" / "In 5 days" / "In 3 weeks" / "In 6 months".
    public static func countdownLabel(_ days: Int) -> String {
        if days <= 0 { return "Today" }
        if days == 1 { return "Tomorrow" }
        if days < 14 { return "In \(days) days" }
        if days < 63 { return "In \(jsRound(Double(days) / 7)) weeks" }
        return "In \(jsRound(Double(days) / 30.44)) months"
    }
}
