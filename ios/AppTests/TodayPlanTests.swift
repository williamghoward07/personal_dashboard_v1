import Foundation
import StudyKit
import Testing
@testable import StudyCopilot

@MainActor struct TodayPlanTests {
    let store = StudyStore(remote: DemoRemote(), storageDirectory: nil)
    init() async throws { await store.refresh(); try await store.refreshTimetable(); try await store.refreshCalendar(AppModel.agendaRange()) }

    @Test func itAnswersWhatNow() {
        let morning = LondonDay.date(LondonDay.key(), "08:00")!, plan = TodayPlan(store, now: morning)
        #expect(plan.next?.uid == "demo-s2" && !plan.isNow)
        #expect(plan.suggestion?.route == .session("demo-s2") && plan.suggestion?.title == "Do your prep")
        #expect(plan.todos.map(\.id) == ["demo-d1", "demo-d2"] && plan.captured.count == 1)
        #expect(plan.agendaDay == LondonDay.key() && !plan.agenda.isEmpty)
    }
    @Test func handedInPrepMakesWayForWork() {
        store.setPrepDone(store.session("demo-s2")!.ref, true)
        let plan = TodayPlan(store, now: LondonDay.date(LondonDay.key(), "08:00")!)
        #expect(plan.suggestion?.route != .session("demo-s2"))
    }
    @Test func onceTodayIsOverItShowsTomorrow() {
        let plan = TodayPlan(store, now: LondonDay.date(LondonDay.key(), "23:30")!)
        #expect(plan.agendaDay == LondonDay.shift(LondonDay.key(), 1) && plan.next?.uid == "demo-s4")
    }
    @Test func searchReachesWhatTheWebsiteCannot() {
        let kinds = Set(SearchHit.find("terraces", in: store).map(\.kind))
        #expect(kinds.isSuperset(of: ["Workspaces", "Sources"]))
    }
    @Test func linksOpenScreens() {
        #expect(Route(path: "session/a%20b") == .session("a b") && Route(path: "nonsense") == nil)
    }
}
