import Testing
@testable import StudyKit

private func habit(_ frequency: String = "daily", days: [Int]? = nil, target: Int? = nil, active: Bool = true,
                   quantifiable: Bool = false, targetValue: Double? = nil,
                   created: String = "2026-08-01T08:00:00.000Z") -> Habit {
    Habit(id: "h1", daysOfWeek: days, frequencyType: frequency, isActive: active, isQuantifiable: quantifiable,
          targetValue: targetValue, weeklyTarget: target, createdAt: created)
}
private func done(_ days: String..., value: Double? = nil) -> [HabitCompletion] {
    days.map { HabitCompletion(completedOn: $0, habitId: "h1", value: value) }
}
private func step(_ id: String, _ core: Bool, _ order: Int) -> HabitStep {
    HabitStep(id: id, habitId: "h1", isCore: core, sortOrder: order, title: id)
}
private func check(_ step: String, _ day: String) -> HabitStepCheck { HabitStepCheck(checkedOn: day, habitId: "h1", stepId: step) }

struct HabitScheduleTests {
    @Test func weekdays() {
        #expect(LondonDay.isoWeekday("2026-08-03") == 1)
        #expect(LondonDay.isoWeekday("2026-08-04") == 2)
        #expect(LondonDay.isoWeekday("2026-08-09") == 7)
    }
    @Test func completionMet() {
        #expect(!HabitLogic.isCompletionMet(habit(), nil))
        #expect(HabitLogic.isCompletionMet(habit(), done("2026-08-03")[0]))
        let h = habit(quantifiable: true, targetValue: 20)
        #expect(!HabitLogic.isCompletionMet(h, done("d", value: 10)[0]))
        #expect(HabitLogic.isCompletionMet(h, done("d", value: 20)[0]))
        #expect(HabitLogic.isCompletionMet(h, done("d", value: 25)[0]))
        #expect(!HabitLogic.isCompletionMet(h, done("d")[0]))
        #expect(HabitLogic.isCompletionMet(habit(quantifiable: true), done("d", value: 1)[0]))
    }
    private func run(_ h: Habit, _ c: [HabitCompletion], _ day: String) -> HabitLogic.Schedule {
        HabitLogic.schedule([h], completions: c, todayKey: day)[0]
    }
    @Test func dailyAlwaysScheduled() {
        let r = run(habit(), [], "2026-08-05")
        #expect(r.scheduledToday && !r.completedToday)
        #expect(HabitLogic.schedule([habit(active: false)], completions: [], todayKey: "2026-08-05").isEmpty)
    }
    @Test func specificDays() {
        let h = habit("specific_days", days: [2, 4])
        #expect(run(h, [], "2026-08-04").scheduledToday)
        #expect(!run(h, [], "2026-08-05").scheduledToday)
    }
    @Test func timesPerWeekDropsOffOnceMet() {
        let h = habit("times_per_week", target: 2)
        #expect(run(h, [], "2026-08-03").scheduledToday)
        #expect(run(h, done("2026-08-03"), "2026-08-04").scheduledToday)
        #expect(!run(h, done("2026-08-03", "2026-08-04"), "2026-08-05").scheduledToday)
    }
    @Test func theDayItIsMetStillCounts() {
        let r = run(habit("times_per_week", target: 1), done("2026-08-03"), "2026-08-03")
        #expect(r.scheduledToday && r.completedToday && !r.isExtraCompletion)
    }
    @Test func extraCompletion() {
        let r = run(habit("times_per_week", target: 1), done("2026-08-03", "2026-08-04"), "2026-08-04")
        #expect(!r.scheduledToday && r.completedToday && r.isExtraCompletion)
    }
    @Test func partialLogs() {
        let q = habit(quantifiable: true, targetValue: 20)
        #expect(!run(q, done("2026-08-05", value: 5), "2026-08-05").completedToday)
        #expect(run(q, done("2026-08-05", value: 20), "2026-08-05").completedToday)
        let w = habit("times_per_week", target: 1, quantifiable: true, targetValue: 20)
        #expect(run(w, done("2026-08-03", value: 5), "2026-08-04").scheduledToday)
    }
    private func week(_ h: Habit, _ c: [HabitCompletion]) -> HabitLogic.WeeklyProgress {
        HabitLogic.weeklyProgress(h, completions: c, weekStartKey: "2026-08-03", weekEndKey: "2026-08-10")
    }
    @Test func weeklyProgress() {
        #expect(week(habit(), []) == .init(completed: 0, target: 0))
        #expect(week(habit("times_per_week", target: 3), done("2026-08-03", "2026-08-05", "2026-08-11"))
                == .init(completed: 2, target: 3))
        #expect(week(habit("times_per_week", target: 1), done("2026-08-03", "2026-08-04")) == .init(completed: 1, target: 1))
        #expect(week(habit("specific_days", days: [1, 3, 5]), done("2026-08-03")) == .init(completed: 1, target: 3))
        let q = habit("times_per_week", target: 2, quantifiable: true, targetValue: 10)
        #expect(week(q, done("2026-08-03", value: 10) + done("2026-08-04", value: 3)) == .init(completed: 1, target: 2))
    }
}

struct HabitStepsTests {
    /// A Monday.
    let mon = "2026-09-14"
    let routine = habit("times_per_week", target: 4)

    @Test func dateKeysCrossBoundaries() {
        #expect(LondonDay.shift("2026-09-30", 1) == "2026-10-01")
        #expect(LondonDay.shift("2026-01-01", -1) == "2025-12-31")
        #expect(LondonDay.shift("2026-03-29", 1) == "2026-03-30")
    }
    @Test func coreAndBonus() {
        let steps = [step("bonus", false, 2), step("bed", true, 1), step("water", true, 0)]
        let split = HabitLogic.splitSteps(steps)
        #expect(split.core.map(\.id) == ["water", "bed"])
        #expect(split.bonus.map(\.id) == ["bonus"])
        let none = HabitLogic.splitSteps([step("a", false, 0), step("b", false, 1)])
        #expect(none.core.map(\.id) == ["a", "b"] && none.bonus.isEmpty)
        #expect(!HabitLogic.dayComplete(steps, checks: [check("water", mon)], dateKey: mon))
        #expect(HabitLogic.dayComplete(steps, checks: [check("water", mon), check("bed", mon)], dateKey: mon))
        #expect(!HabitLogic.dayComplete(steps, checks: [check("water", mon), check("bed", "2026-09-13")], dateKey: mon))
        #expect(!HabitLogic.dayComplete([], checks: [], dateKey: mon))
    }
    private func status(_ h: Habit, _ c: [HabitCompletion], _ today: String) -> HabitLogic.WeekStatus {
        HabitLogic.routineWeekStatus(h, completions: c, todayKey: today, weekStartKey: mon)
    }
    @Test func weekStatuses() {
        #expect(status(routine, done(mon), "2026-09-15") == .init(done: 1, target: 4, remaining: 3, daysLeft: 6, state: .onTrack))
        #expect(status(routine, [], "2026-09-18").state == .behind)
        #expect(status(routine, [], "2026-09-17").state == .everyDayCounts)
        #expect(status(routine, done(mon, "2026-09-15", "2026-09-17"), "2026-09-17")
                == .init(done: 3, target: 4, remaining: 1, daysLeft: 3, state: .onTrack))
        #expect(status(habit("times_per_week", target: 2), done(mon, "2026-09-15", "2026-09-16"), "2026-09-16")
                == .init(done: 2, target: 2, remaining: 0, daysLeft: 4, state: .met))
        #expect(status(habit("specific_days", days: [1, 3, 5]), done(mon), "2026-09-16")
                == .init(done: 1, target: 3, remaining: 2, daysLeft: 2, state: .everyDayCounts))
    }
    @Test func labelForEveryState() {
        for today in ["2026-09-15", "2026-09-17", "2026-09-18"] {
            #expect(!HabitLogic.weekStatusLabel(status(routine, [], today)).isEmpty)
        }
        #expect(HabitLogic.weekStatusLabel(status(habit("times_per_week", target: 1), done(mon), mon)).contains("done"))
    }
    @Test func dontMissTwice() {
        let wed = "2026-09-16"
        func missed(_ h: Habit, _ c: [HabitCompletion]) -> Bool { HabitLogic.missedLastTwo(h, completions: c, todayKey: wed) }
        #expect(!missed(routine, done("2026-09-14")))
        #expect(missed(routine, done("2026-09-13")))
        #expect(!missed(habit("times_per_week", target: 4, created: "2026-09-15T07:00:00.000Z"), []))
        let mwf = habit("specific_days", days: [1, 3, 5])
        #expect(!missed(mwf, done("2026-09-14")))
        #expect(missed(mwf, done("2026-09-15")))
    }
    @Test func cutoffIsLondonTime() {
        #expect(HabitLogic.isPastCutoff(at("2026-09-16T10:30:00Z")))
        #expect(!HabitLogic.isPastCutoff(at("2026-09-16T09:30:00Z")))
        #expect(!HabitLogic.isPastCutoff(at("2026-01-16T10:30:00Z")))
    }
}

struct HabitHeatmapTests {
    @Test(arguments: ["2026-08-17", "2026-08-19", "2026-08-23"])
    func grid(_ day: String) {
        let grid = HabitLogic.buildDateGrid(now: at("\(day)T12:00:00Z"))
        #expect(grid.count == 14)
        #expect(grid.allSatisfy { $0.count == 7 })
        #expect(grid.allSatisfy { LondonDay.isoWeekday($0[0].date) == 1 && LondonDay.isoWeekday($0[6].date) == 7 })
        let flat = grid.flatMap { $0 }
        #expect(zip(flat, flat.dropFirst()).allSatisfy { LondonDay.days(from: $0.date, to: $1.date) == 1 })
        #expect(grid[13].contains { $0.date == day && !$0.isFuture })
        #expect(flat.allSatisfy { $0.isFuture == ($0.date > day) })
    }
    private func column(_ monday: String) -> [HabitLogic.HeatmapCell] {
        (0..<7).map { .init(date: LondonDay.shift(monday, $0), isFuture: false) }
    }
    @Test func monthLabels() {
        #expect(HabitLogic.monthLabels([column("2026-08-03")]) == ["Aug"])
        let grid = ["2026-07-27", "2026-08-03", "2026-08-10", "2026-08-31", "2026-09-07"].map(column)
        #expect(HabitLogic.monthLabels(grid) == ["Jul", "Aug", nil, nil, "Sep"])
    }
    @Test func cellStatus() {
        let q = habit(quantifiable: true, targetValue: 10)
        #expect(HabitLogic.heatmapStatus(q, done("d", value: 3)[0]) == .partial)
        #expect(HabitLogic.heatmapStatus(q, done("d", value: 10)[0]) == .met)
        #expect(HabitLogic.heatmapStatus(q, done("d")[0]) == nil)
        #expect(HabitLogic.heatmapStatus(habit(), done("d")[0]) == .met)
    }
}
