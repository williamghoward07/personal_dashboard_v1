import Foundation
import Testing
@testable import StudyKit

struct LondonDayTests {
    @Test func weekRollsOverAtTheMondayBoundary() {
        let sunday = LondonDay.week(at("2026-08-09T20:00:00.000Z")), monday = LondonDay.week(at("2026-08-10T20:00:00.000Z"))
        #expect(sunday.startKey == "2026-08-03" && sunday.endKey == "2026-08-10")
        #expect(monday.startKey == "2026-08-10" && monday.endKey == "2026-08-17")
    }
    @Test func lateSundayAndEarlyMonday() {
        #expect(LondonDay.week(at("2026-08-09T22:30:00.000Z")).startKey == "2026-08-03")
        #expect(LondonDay.week(at("2026-08-09T23:30:00.000Z")).startKey == "2026-08-10")
    }
    @Test func weekAcrossClocksGoingBack() {
        #expect(LondonDay.week(at("2026-10-24T12:00:00.000Z")).startKey == "2026-10-19")
        #expect(LondonDay.week(at("2026-10-26T12:00:00.000Z")).startKey == "2026-10-26")
    }
    @Test func weekAcrossClocksGoingForward() {
        let week = LondonDay.week(at("2026-03-30T12:00:00.000Z"))
        #expect(week.startKey == "2026-03-30" && week.endKey == "2026-04-06")
    }
    @Test func dayIsTheLondonDay() {
        #expect(LondonDay.day(at("2026-08-10T00:30:00.000Z")).startKey == "2026-08-10")
        #expect(LondonDay.day(at("2026-01-14T23:45:00.000Z")).startKey == "2026-01-14")
        #expect(LondonDay.key(at("2026-07-14T23:30:00Z")) == "2026-07-15")
    }

    @Test(arguments: [
        "2026-12-24T18:30:00Z", "2026-12-24T18:30:00+00:00", "2026-12-24T18:30:00+00", "2026-12-24 18:30:00+00",
        "2026-12-24T19:30:00+01:00", "2026-12-24T18:30Z", "2026-12-24T18:30:00",
    ])
    func parsesEveryShape(_ value: String) {
        #expect(Instant.parse(value) == Date(timeIntervalSince1970: 1_798_137_000))
    }
    @Test func fractionalSecondsAndBareDays() {
        let base = 1_798_137_000.0
        #expect(abs(at("2026-12-24T18:30:00.5Z").timeIntervalSince1970 - base - 0.5) < 0.001)
        #expect(abs(at("2026-12-24T18:30:00.123456+00:00").timeIntervalSince1970 - base - 0.123456) < 0.001)
        #expect(at("2026-12-24") == at("2026-12-24T00:00:00Z"))
        #expect(Instant.parse("yesterday-ish") == nil && Instant.parse(nil) == nil)
        #expect(Instant.string(at("2026-12-24T18:30:00.25Z")) == "2026-12-24T18:30:00.250Z")
    }

    @Test func springForward() {
        #expect(Instant.string(LondonDay.start("2026-03-29")!) == "2026-03-29T00:00:00.000Z")
        #expect(Instant.string(LondonDay.start("2026-03-30")!) == "2026-03-29T23:00:00.000Z")
        #expect(Instant.string(LondonDay.date("2026-03-29", "10:00")!) == "2026-03-29T09:00:00.000Z")
        #expect(LondonDay.days(from: "2026-03-28", to: "2026-03-30") == 2)
        #expect(LondonDay.shift("2026-03-28", 1) == "2026-03-29")
    }
    @Test func fallBack() {
        #expect(Instant.string(LondonDay.start("2026-10-25")!) == "2026-10-24T23:00:00.000Z")
        #expect(Instant.string(LondonDay.start("2026-10-26")!) == "2026-10-26T00:00:00.000Z")
        #expect(Instant.string(LondonDay.date("2026-10-25", "10:00")!) == "2026-10-25T10:00:00.000Z")
        #expect(LondonDay.days(from: "2026-10-24", to: "2026-10-26") == 2)
        #expect(LondonDay.shift("2026-10-25", 1) == "2026-10-26")
    }
    @Test func ignoresTheProcessTimeZone() {
        let before = NSTimeZone.default
        defer { NSTimeZone.default = before }
        for name in ["Pacific/Auckland", "America/Los_Angeles"] {
            NSTimeZone.default = TimeZone(identifier: name)!
            #expect(LondonDay.key(at("2026-07-14T23:30:00Z")) == "2026-07-15")
            #expect(Instant.string(LondonDay.start("2026-07-15")!) == "2026-07-14T23:00:00.000Z")
            #expect(Instant.parse("2026-07-15") == at("2026-07-15T00:00:00Z"))
        }
    }
}
