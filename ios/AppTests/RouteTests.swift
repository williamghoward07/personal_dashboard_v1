import Foundation
import StudyKit
import Testing
@testable import StudyCopilot

struct RouteTests {
    @Test func everyRouteCanBeOpenedFromALink() {
        let paths: [(String, Route)] = [("session/a", .session("a")), ("work/a", .work("a")), ("event/a", .event("a")), ("sessions", .sessions), ("tests", .tests), ("announcements", .announcements),
            ("announcement/a", .announcement("a")), ("coursework", .coursework), ("coursework/a", .courseworkTask("a")), ("module/a", .module("a")), ("workspaces", .workspaces), ("workspace/a", .workspace("a")),
            ("folder/a", .folder("a")), ("todo/a", .todo("a")), ("inbox", .inbox), ("habit/a", .habit("a")), ("people", .people), ("person/a", .person("a")), ("follows", .follows), ("places", .places),
            ("conversation/a", .conversation("a")), ("money", .money), ("bible", .bible), ("bible/a", .bibleSession("a")), ("bible-history", .bibleHistory), ("passages", .passages), ("passage/a", .passage("a")),
            ("research", .research), ("apps", .apps), ("ai-usage", .aiUsage), ("settings", .settings), ("sync", .sync)]
        for (path, route) in paths { #expect(Route(path: path) == route, "\(path)") }
        #expect(Route(path: "nonsense") == nil)
    }
    @Test func idsWithOddCharactersSurvive() { #expect(Route(path: "session/a%2Fb%20c") == .session("a/b c")) }
}

struct FormTests {
    @Test func fillingAPersonAddsAndNeverWipes() {
        var p = Person(email: "old@example.com", fullName: "Priya", notes: "Likes maps", tags: ["careers"])
        p.fill(from: .init(phone: "0100", notes: "Climbs", tags: ["careers", "climbing"]))
        #expect(p.fullName == "Priya" && p.email == "old@example.com" && p.phone == "0100")
        #expect(p.notes == "Likes maps\nClimbs" && p.tags == ["careers", "climbing"])
    }
    @MainActor @Test func calendarKeepsAFortnightAndFetchesOtherWeeksAlone() {
        let kept = AppModel.agendaRange()
        #expect(CalendarView.range(for: LondonDay.key()) == kept)
        #expect(CalendarView.range(for: LondonDay.shift(kept.endKey, -1)) == kept)
        let later = CalendarView.range(for: LondonDay.shift(kept.endKey, 3))
        #expect(later.startKey == kept.endKey && later.endKey == LondonDay.shift(kept.endKey, 7))
    }
}
