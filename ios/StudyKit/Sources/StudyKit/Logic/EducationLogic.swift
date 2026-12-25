import Foundation

/// Coursework deadline risk and ordering (lib/education/deadline-risk.ts, widgets/academic).
public enum EducationLogic {
    public enum RiskLevel: String, Sendable, Hashable { case high, medium, low }

    public struct TaskRisk: Sendable, Hashable, Identifiable {
        public var task: CourseworkTask
        public var daysUntilDue, minutesLogged: Int
        public var riskLevel: RiskLevel
        public var id: String { task.id }
        public init(task: CourseworkTask, daysUntilDue: Int, minutesLogged: Int, riskLevel: RiskLevel) {
            self.task = task; self.daysUntilDue = daysUntilDue; self.minutesLogged = minutesLogged; self.riskLevel = riskLevel
        }
    }

    public static let highRiskDays = 3, mediumRiskDays = 7, lowProgressMinutes = 60

    /// Nil when there's nothing to count down: no due date, done, or overdue.
    public static func taskRisk(_ task: CourseworkTask, minutesLogged: Int, today: String) -> TaskRisk? {
        guard let due = task.dueDate, !due.isEmpty, task.status != "Done",
              let a = Instant.parse(due), let b = Instant.parse(today) else { return nil }
        let days = Int((a.timeIntervalSince(b) / 86_400).rounded(.up))
        if days < 0 { return nil }
        let low = minutesLogged < lowProgressMinutes
        let level: RiskLevel = days <= highRiskDays && low ? .high : days <= mediumRiskDays && low ? .medium : .low
        return TaskRisk(task: task, daysUntilDue: days, minutesLogged: minutesLogged, riskLevel: level)
    }

    public static func minutesByTask(_ logs: [TaskTimeLog]) -> [String: Int] {
        logs.reduce(into: [:]) { $0[$1.taskId, default: 0] += $1.minutesSpent }
    }

    /// The "At risk" list: high and medium risk tasks of these modules, soonest first.
    public static func atRisk(_ tasks: [CourseworkTask], logs: [TaskTimeLog], moduleIds: [String], today: String) -> [TaskRisk] {
        let minutes = minutesByTask(logs), modules = Set(moduleIds)
        return tasks.filter { $0.moduleId.map(modules.contains) ?? false }
            .compactMap { taskRisk($0, minutesLogged: minutes[$0.id] ?? 0, today: today) }
            .filter { $0.riskLevel != .low }
            .stableSorted { $0.daysUntilDue - $1.daysUntilDue }
    }

    /// "Due today · 0m logged" / "3d left · 25m logged"
    public static func riskLabel(_ r: TaskRisk) -> String {
        "\(r.daysUntilDue == 0 ? "Due today" : "\(r.daysUntilDue)d left") · \(r.minutesLogged)m logged"
    }

    /// The flat tasks view: these modules' tasks by due date, undated last.
    public static func byDueDate(_ tasks: [CourseworkTask], moduleIds: [String]) -> [CourseworkTask] {
        let modules = Set(moduleIds)
        return tasks.filter { $0.moduleId.map(modules.contains) ?? false }.stableSorted { a, b in
            switch (a.dueDate, b.dueDate) {
            case let (x?, y?): compare(x, y)
            case (nil, nil): 0
            case (nil, _): 1
            default: -1
            }
        }
    }
}
