import Foundation
import Testing
@testable import StudyKit

private func parse(_ text: String, _ year: Int = 2026) -> WorkLogic.TitleDate? { WorkLogic.parseTitleDate(text, yearStart: year) }
private func d(_ date: String, _ time: String? = nil, end: String? = nil) -> WorkLogic.TitleDate {
    .init(date: date, endDate: end, time: time)
}

struct TitleDateTests {
    @Test func dayAndMonth() {
        #expect(parse("Formative Discussion Post I, due 13 November") == d("2026-11-13"))
        #expect(parse("Formative Discussion Posts Due 11 December") == d("2026-12-11"))
    }
    @Test func ordinalYearAndTime() {
        #expect(parse("Summative Essay due 16th February 2027 by 2pm (CMP002/ESFN41)") == d("2027-02-16", "14:00"))
        #expect(parse("Formative Essay due 24th November 2026 by 2pm") == d("2026-11-24", "14:00"))
    }
    @Test func weekdayAbbreviationAndMorning() { #expect(parse("Lecture 1 - Mon 5th Oct 2026, 10am, ER201") == d("2026-10-05", "10:00")) }
    @Test func weekdayCommaColon() { #expect(parse("Monday, 9 November: Borders and Migration (Prof Lauren Martin)") == d("2026-11-09")) }
    @Test func bracketsAfterWeekLabel() {
        #expect(parse("BLOCK 1.1, DRB, Week 1 (5 October) - Conservation") == d("2026-10-05"))
        #expect(parse("BLOCK 1.2, DRB, Week 5 (2 November)") == d("2026-11-02"))
        #expect(parse("Week 2 (12 October)") == d("2026-10-12"))
    }
    @Test func abbreviationWithStop() { #expect(parse("Reading for 9 Nov.") == d("2026-11-09")) }
    @Test func numericDates() {
        #expect(parse("Deadline 12/11/2026") == d("2026-11-12"))
        #expect(parse("Deadline 12.11.26 at 14:30") == d("2026-11-12", "14:30"))
        #expect(parse("Uploaded 2026-11-12") == d("2026-11-12"))
    }
    @Test func ranges() {
        #expect(parse("2-6 November: Workshop I - Crisis of Democracy") == d("2026-11-02", end: "2026-11-06"))
        #expect(parse("30 November-4 December: Workshop on Border Crises") == d("2026-11-30", end: "2026-12-04"))
        #expect(parse("28 December – 1 January") == d("2026-12-28", end: "2027-01-01"))
    }
    @Test func timeRangeStart() {
        #expect(parse("Tutorial on 13 November, 11:00-12.00, W007") == d("2026-11-13", "11:00"))
        #expect(parse("Tutorial 13 November") == nil)
    }
    @Test func noonAndTwelve() {
        #expect(parse("Due 3 March by 12 noon") == d("2027-03-03", "12:00"))
        #expect(parse("Due 3 March by 12pm") == d("2027-03-03", "12:00"))
        #expect(parse("Due 3 March by 12am") == d("2027-03-03", "00:00"))
    }
    @Test func monthFirst() { #expect(parse("Due November 13th, 2026") == d("2026-11-13")) }
    @Test func firstOfSeveral() { #expect(parse("Released 5 October, due 13 November") == d("2026-10-05")) }

    @Test func academicYearPlacement() {
        #expect(parse("1 August")?.date == "2026-08-01")
        #expect(parse("31 July")?.date == "2027-07-31")
        #expect(parse("7 May")?.date == "2027-05-07")
        #expect(parse("7 May", 2027)?.date == "2028-05-07")
    }
    @Test func keepsAWrittenYear() { #expect(parse("5 October 2025")?.date == "2025-10-05") }

    @Test(arguments: ["Week 12: Introduction Lecture", "Weeks 13-15: Geographic Research", "Lecture 3", "BLOCK 1.2",
                      "Block 1: Climate", "L3: Rivers and floods", "Start Here - Module Information", "Week 3 November reading",
                      "Lecture 3 November", "31 November", "30 February", "29 February", "31/04/2027", "13/13/2026",
                      "Chapter 3 may help", "Read pages 3 may be useful", "Workshop on 12 sites"])
    func notDates(_ text: String) { #expect(parse(text) == nil) }

    @Test func leapYear() { #expect(parse("29 February", 2027)?.date == "2028-02-29") }
    @Test func backwardsRange() { #expect(parse("6-2 November") == d("2026-11-02")) }
    @Test func longSpanKeepsItsStart() { #expect(parse("1 October - 30 November: Block 1") == d("2026-10-01")) }
    @Test func sectionNumberIsNotATime() { #expect(parse("BLOCK 1.10 - 5 October") == d("2026-10-05")) }

    @Test func skipAfter() {
        func skip(_ t: String) -> WorkLogic.TitleDate? { WorkLogic.parseTitleDate(t, yearStart: 2026, skipAfter: #"\bupdated\s*$"#) }
        #expect(skip("Lecture slides 5 Oct, updated 9 Nov") == d("2026-10-05"))
        #expect(skip("Lecture slides updated 9 Nov") == nil)
        #expect(skip("Slides updated 9-10 Nov") == nil)
        #expect(parse("Lecture slides updated 9 Nov") == d("2026-11-09"))
        #expect(WorkLogic.findTitleDate("13/10/2026 : Human Geography", yearStart: 2026)
                == .init(date: "2026-10-13", index: 0, length: 10))
    }
}

struct WorkDateKeyTests {
    @Test func addsDays() {
        #expect(WorkLogic.addDays("2026-10-31", 1) == "2026-11-01")
        #expect(WorkLogic.addDays("2026-10-25", 1) == "2026-10-26")
        #expect(WorkLogic.addDays("2026-12-31", 1) == "2027-01-01")
        #expect(WorkLogic.addDays("2026-10-05", -77) == "2026-07-20")
    }
    @Test func countsDays() {
        #expect(WorkLogic.daysBetween("2026-07-20", "2026-10-05") == 77)
        #expect(WorkLogic.daysBetween("2026-10-05", "2026-07-20") == -77)
    }
    @Test func mondays() {
        #expect(WorkLogic.mondayOf("2026-10-05") == "2026-10-05")
        #expect(WorkLogic.mondayOf("2026-10-11") == "2026-10-05")
        #expect(WorkLogic.mondayOf("2026-11-12") == "2026-11-09")
        #expect(WorkLogic.mondayOf("2027-03-31") == "2027-03-29")
    }
    @Test func validates() {
        #expect(WorkLogic.isDateKey("2026-11-12"))
        #expect(!WorkLogic.isDateKey("2026-02-30"))
        #expect(!WorkLogic.isDateKey("12/11/2026"))
        #expect(!WorkLogic.isDateKey(nil))
    }
    @Test func academicYear() {
        #expect(WorkLogic.academicYearStart("2026-11-12") == 2026)
        #expect(WorkLogic.academicYearStart("2027-02-16") == 2026)
        #expect(WorkLogic.academicYearStart("2027-08-01") == 2027)
        #expect(WorkLogic.academicYearStart(at("2027-07-31T23:30:00Z")) == 2027)
    }
    @Test func londonWallTime() {
        for day in ["2026-03-28", "2026-03-29", "2026-03-30", "2026-10-20", "2026-10-24", "2026-10-25", "2026-10-26", "2026-11-26"] {
            for time in ["00:30", "02:30", "09:00", "14:00", "23:59"] {
                #expect(WorkLogic.londonWallTimeToIso(day, time) == LondonDay.date(day, time).map(Instant.string))
            }
        }
        #expect(WorkLogic.londonWallTimeToIso("2026-10-25", "14:00") == "2026-10-25T14:00:00.000Z")
        #expect(WorkLogic.londonWallTimeToIso("2026-03-29", "14:00") == "2026-03-29T13:00:00.000Z")
        #expect(WorkLogic.londonWallTimeToIso("2026-02-30", "14:00") == nil)
        #expect(WorkLogic.londonWallTimeToIso("2026-11-26", "25:00") == nil)
    }
    @Test func movesTheTimeWithTheDay() { #expect(WorkLogic.dueAtOnDay("2026-11-11T14:00:00Z", "2026-11-26") == "2026-11-26T14:00:00.000Z") }
    @Test func keepsWallTimeAcrossClockChange() {
        #expect(WorkLogic.dueAtOnDay("2026-10-20T13:00:00Z", "2026-11-03") == "2026-11-03T14:00:00.000Z")
        #expect(WorkLogic.dueAtOnDay("2026-11-11T14:00:00Z", "2026-10-25") == "2026-10-25T14:00:00.000Z")
        #expect(WorkLogic.dueAtOnDay("2026-11-11T14:00:00Z", "2027-03-28") == "2027-03-28T13:00:00.000Z")
    }
    @Test func readsTheLondonDayOfALateTime() {
        #expect(WorkLogic.dueAtOnDay("2026-10-20T23:30:00Z", "2026-10-21") == "2026-10-20T23:30:00Z")
        #expect(WorkLogic.dueAtOnDay("2026-10-20T23:30:00Z", "2026-10-28") == "2026-10-28T00:30:00.000Z")
    }
    @Test func noTimeStaysNoTime() {
        #expect(WorkLogic.dueAtOnDay(nil, "2026-11-26") == nil)
        #expect(WorkLogic.dueAtOnDay("2026-11-26T14:00:00Z", "2026-11-26") == "2026-11-26T14:00:00Z")
    }
}

struct KeyDateEditTests {
    private let now = at("2026-11-12T10:00:00Z")
    private func fields(_ edit: WorkLogic.KeyDateEdit, stored: String? = nil) throws -> [String: JSONValue] {
        try WorkLogic.editFields(edit, storedDueAt: stored, now: now)
    }
    @Test func movesAStoredTime() throws {
        let f = try fields(.init(dueOn: "2026-11-26"), stored: "2026-11-11T14:00:00Z")
        #expect(f["due_on"] == "2026-11-26")
        #expect(f["due_at"] == "2026-11-26T14:00:00.000Z")
        #expect(f["status"] == "confirmed")
    }
    @Test func keepsWallTime() throws {
        #expect(try fields(.init(dueOn: "2026-11-03"), stored: "2026-10-20T13:00:00Z")["due_at"] == "2026-11-03T14:00:00.000Z")
    }
    @Test func noTime() throws { #expect(try fields(.init(dueOn: "2026-11-26"))["due_at"] == .null) }
    @Test func explicitTimeWins() throws {
        #expect(try fields(.init(dueOn: "2026-11-26", dueAt: .some(nil)), stored: "2026-11-11T14:00:00Z")["due_at"] == .null)
        #expect(try fields(.init(dueOn: "2026-11-26", dueAt: "2026-11-26T09:00:00Z"))["due_at"] == "2026-11-26T09:00:00Z")
    }
    @Test func validates() {
        #expect(throws: WorkLogic.EditError("Not a valid date")) { try fields(.init(dueOn: "2026-02-30")) }
        #expect(throws: WorkLogic.EditError("Not a valid time")) { try fields(.init(dueOn: "2026-02-20", dueAt: "soon")) }
        #expect(throws: WorkLogic.EditError("A title is required")) { try fields(.init(dueOn: "2026-02-20", title: "  ")) }
        #expect(throws: WorkLogic.EditError("Unknown category")) { try fields(.init(dueOn: "2026-02-20", category: "lecture_prep")) }
    }
}
