import Foundation

/// Habit scheduling, morning-routine steps and the heatmap grid (lib/habits).
/// The web app has no streak counter, so there is none here.
public enum HabitLogic {
    // MARK: Schedule

    /// A plain habit is met by the row existing; a quantifiable one only once the value reaches the target.
    public static func isCompletionMet(_ habit: Habit, _ completion: HabitCompletion?) -> Bool {
        guard let completion else { return false }
        guard habit.isQuantifiable, let target = habit.targetValue else { return true }
        return completion.value.map { $0 >= target } ?? false
    }

    public struct Schedule: Sendable, Hashable, Identifiable {
        public let habit: Habit
        public let scheduledToday: Bool
        public let completedToday: Bool
        /// Done today but not scheduled today.
        public let isExtraCompletion: Bool
        public var id: String { habit.id }
        public init(habit: Habit, scheduledToday: Bool, completedToday: Bool, isExtraCompletion: Bool) {
            self.habit = habit; self.scheduledToday = scheduledToday
            self.completedToday = completedToday; self.isExtraCompletion = isExtraCompletion
        }
    }

    public static func schedule(_ habits: [Habit], completions: [HabitCompletion], todayKey: String) -> [Schedule] {
        let weekday = LondonDay.isoWeekday(todayKey)
        return habits.filter(\.isActive).map { habit in
            let own = completions.filter { $0.habitId == habit.id }
            let done = isCompletionMet(habit, own.first { $0.completedOn == todayKey })
            let scheduled: Bool
            switch habit.frequencyType {
            case "daily": scheduled = true
            case "specific_days": scheduled = (habit.daysOfWeek ?? []).contains(weekday)
            default:
                // times_per_week: today's own tick is left out, so the habit only drops off tomorrow.
                // As on the web, every earlier completion passed in counts, not just this week's.
                let target = habit.weeklyTarget ?? 0
                let before = own.count { $0.completedOn != todayKey && isCompletionMet(habit, $0) }
                scheduled = target <= 0 || before < target
            }
            return Schedule(habit: habit, scheduledToday: scheduled, completedToday: done,
                            isExtraCompletion: done && !scheduled)
        }
    }

    public struct WeeklyProgress: Sendable, Hashable {
        public let completed: Int
        public let target: Int
        public init(completed: Int, target: Int) { self.completed = completed; self.target = target }
    }

    /// Met completions in `[weekStartKey, weekEndKey)`, capped at the target. Daily habits give 0 of 0.
    public static func weeklyProgress(_ habit: Habit, completions: [HabitCompletion], weekStartKey: String,
                                      weekEndKey: String) -> WeeklyProgress {
        if habit.frequencyType == "daily" { return WeeklyProgress(completed: 0, target: 0) }
        let target = habit.frequencyType == "times_per_week" ? (habit.weeklyTarget ?? 0) : (habit.daysOfWeek ?? []).count
        let done = completions.count {
            $0.habitId == habit.id && $0.completedOn >= weekStartKey && $0.completedOn < weekEndKey
                && isCompletionMet(habit, $0)
        }
        return WeeklyProgress(completed: min(done, target), target: target)
    }

    // MARK: Steps (the morning routine)

    public static let suggestedCoreSteps = ["Drink a glass of water", "Make your bed", "Look at today's plan"]
    public static let suggestedBonusSteps = ["Stretch for 5 minutes", "Read a Bible passage", "Step outside for 5 minutes"]
    public static let defaultRoutineTarget = 4
    public static let morningCutoffHour = 11

    public struct SplitSteps: Sendable, Hashable {
        public let core: [HabitStep]
        public let bonus: [HabitStep]
        public init(core: [HabitStep], bonus: [HabitStep]) { self.core = core; self.bonus = bonus }
    }

    /// With nothing flagged core, every step is core.
    public static func splitSteps(_ steps: [HabitStep]) -> SplitSteps {
        let sorted = steps.stableSorted {
            let c = compare($0.sortOrder, $1.sortOrder)
            return c == 0 ? compare($0.createdAt, $1.createdAt) : c
        }
        if !sorted.contains(where: \.isCore) { return SplitSteps(core: sorted, bonus: []) }
        return SplitSteps(core: sorted.filter(\.isCore), bonus: sorted.filter { !$0.isCore })
    }

    public static func checkedStepIds(_ checks: [HabitStepCheck], dateKey: String) -> Set<String> {
        Set(checks.filter { $0.checkedOn == dateKey }.map(\.stepId))
    }

    /// Every core step ticked that day.
    public static func dayComplete(_ steps: [HabitStep], checks: [HabitStepCheck], dateKey: String) -> Bool {
        let core = splitSteps(steps).core, checked = checkedStepIds(checks, dateKey: dateKey)
        return !core.isEmpty && core.allSatisfy { checked.contains($0.id) }
    }

    private static func scheduledOn(_ habit: Habit, _ key: String) -> Bool {
        habit.frequencyType == "specific_days" ? (habit.daysOfWeek ?? []).contains(LondonDay.isoWeekday(key)) : true
    }

    private static func metOn(_ habit: Habit, _ completions: [HabitCompletion], _ key: String) -> Bool {
        isCompletionMet(habit, completions.first { $0.habitId == habit.id && $0.completedOn == key })
    }

    public enum WeekState: String, Sendable, Hashable, CaseIterable {
        case met, onTrack = "on_track", everyDayCounts = "every_day_counts", behind
    }

    public struct WeekStatus: Sendable, Hashable {
        public let done, target, remaining: Int
        /// Scheduled days still open this week (today counts unless already done).
        public let daysLeft: Int
        public let state: WeekState
        public init(done: Int, target: Int, remaining: Int, daysLeft: Int, state: WeekState) {
            self.done = done; self.target = target; self.remaining = remaining; self.daysLeft = daysLeft; self.state = state
        }
    }

    /// How the Monday-to-Sunday week starting `weekStartKey` is going.
    public static func routineWeekStatus(_ habit: Habit, completions: [HabitCompletion], todayKey: String,
                                         weekStartKey: String) -> WeekStatus {
        let days = (0..<7).map { LondonDay.shift(weekStartKey, $0) }
        let target = habit.frequencyType == "times_per_week"
            ? (habit.weeklyTarget ?? 0) : days.count { scheduledOn(habit, $0) }
        let done = days.count { $0 <= todayKey && metOn(habit, completions, $0) }
        let remaining = max(0, target - done)
        let doneToday = metOn(habit, completions, todayKey)
        let left = days.count { ($0 > todayKey || ($0 == todayKey && !doneToday)) && scheduledOn(habit, $0) }
        let state: WeekState = remaining == 0 ? .met : remaining > left ? .behind
            : remaining == left ? .everyDayCounts : .onTrack
        return WeekStatus(done: min(done, target), target: target, remaining: remaining, daysLeft: left, state: state)
    }

    /// "Don't miss twice": the last two scheduled days before today were both missed.
    public static func missedLastTwo(_ habit: Habit, completions: [HabitCompletion], todayKey: String) -> Bool {
        let created = LondonDay.key(of: habit.createdAt) ?? ""
        var previous: [String] = []
        for back in 1...14 where previous.count < 2 {
            let day = LondonDay.shift(todayKey, -back)
            if day < created { break }
            if scheduledOn(habit, day) { previous.append(day) }
        }
        return previous.count == 2 && previous.allSatisfy { !metOn(habit, completions, $0) }
    }

    /// Whether it is past `hour`:00 in London.
    public static func isPastCutoff(_ now: Date, hour: Int = morningCutoffHour) -> Bool {
        LondonDay.calendar.component(.hour, from: now) >= hour
    }

    public static func weekStatusLabel(_ status: WeekStatus) -> String {
        switch status.state {
        case .met: "Week done — anything more is a bonus."
        case .onTrack: "On track — \(status.remaining) more this week, \(status.daysLeft) days to do it."
        case .everyDayCounts:
            "\(status.remaining) more needed, \(status.daysLeft) day\(status.daysLeft == 1 ? "" : "s") left — every day counts."
        case .behind: "Target's out of reach this week — get as close as you can."
        }
    }

    // MARK: Heatmap

    public struct HeatmapCell: Sendable, Hashable, Identifiable {
        public let date: String
        public let isFuture: Bool
        public var id: String { date }
        public init(date: String, isFuture: Bool) { self.date = date; self.isFuture = isFuture }
    }

    public enum HeatmapStatus: String, Sendable, Hashable { case met, partial }

    public static let heatmapDayLabels = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    private static let weeks = 14

    /// 14 Monday-first weeks ending with the current one.
    public static func buildDateGrid(now: Date) -> [[HeatmapCell]] {
        let today = LondonDay.key(now)
        let start = LondonDay.shift(LondonDay.monday(of: today), -(weeks - 1) * 7)
        return (0..<weeks).map { w in
            (0..<7).map { d in
                let key = LondonDay.shift(start, w * 7 + d)
                return HeatmapCell(date: key, isFuture: key > today)
            }
        }
    }

    /// A month label on each column whose Monday starts a new month.
    public static func monthLabels(_ grid: [[HeatmapCell]]) -> [String?] {
        var last = 0
        return grid.map { week in
            guard let month = week.first.flatMap({ Int($0.date.dropFirst(5).prefix(2)) }), month != last else { return nil }
            last = month
            return EnglishDate.abbrev(month)
        }
    }

    /// How a day's completion row shades its cell; nil when there is no row (or no value yet).
    public static func heatmapStatus(_ habit: Habit, _ completion: HabitCompletion) -> HeatmapStatus? {
        guard habit.isQuantifiable, let target = habit.targetValue else { return .met }
        return completion.value.map { $0 >= target ? .met : .partial }
    }
}
