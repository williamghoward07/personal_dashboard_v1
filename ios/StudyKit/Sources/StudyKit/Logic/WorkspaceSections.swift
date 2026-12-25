import Foundation

// Sections, ranking, stats, readings and study time (lib/workspaces).

extension WorkspaceLogic {
    // MARK: Sections (layout.ts). Keys are the stored strings.

    public static let sectionKeys = ["stats", "sources", "readings", "actions", "log", "time"]
    public static let columnSectionKeys = ["sources", "readings", "actions", "log"]
    public static func sectionLabel(_ key: String) -> String {
        ["stats": "Stats", "sources": "Sources", "readings": "Weekly readings", "actions": "Next actions",
         "log": "Thinking log", "time": "Study time"][key] ?? key
    }
    public static func isShown(_ hidden: [String], _ key: String) -> Bool { !hidden.contains(key) }

    // A stat card only makes sense while the sections it summarises are shown.
    public static func visibleStatCards(_ hidden: [String]) -> [String] {
        if hidden.contains("stats") { return [] }
        let requires = [("time", ["time"]), ("tasks", ["actions"]), ("footprint", ["sources"]),
                        ("coupling", ["actions", "sources"]), ("log", ["log"])]
        return requires.filter { $0.1.allSatisfy { isShown(hidden, $0) } }.map(\.0)
    }

    public struct ColumnLayout: Sendable, Hashable {
        public var expanded, collapsed: [String]
        public init(expanded: [String], collapsed: [String]) { self.expanded = expanded; self.collapsed = collapsed }
    }
    public static func columnLayout(hidden: [String], collapsed: [String]) -> ColumnLayout {
        let shown = columnSectionKeys.filter { isShown(hidden, $0) }
        return ColumnLayout(expanded: shown.filter { !collapsed.contains($0) }, collapsed: shown.filter { collapsed.contains($0) })
    }
    /// Adds or removes a key, keeping the canonical order.
    public static func toggleSection(_ list: [String], _ key: String) -> [String] {
        var next = Set(list)
        if next.remove(key) == nil { next.insert(key) }
        return sectionKeys.filter(next.contains)
    }

    // MARK: Launch set

    /// The pages "Launch set" opens: unfinished sources, in the order given.
    public static func launchURLs(_ sources: [WorkspaceLink]) -> [String] { sources.filter(isOpenLink).map(\.url) }

    // MARK: Glance

    public struct GlanceRow: Sendable, Hashable, Identifiable {
        public var workspace: Workspace
        public var lastOpenedAt: String?
        public var openActions: Int
        public var id: String { workspace.id }
        public init(workspace: Workspace, lastOpenedAt: String? = nil, openActions: Int = 0) {
            self.workspace = workspace; self.lastOpenedAt = lastOpenedAt; self.openActions = openActions
        }
    }

    /// Active workspaces, most recently opened first; never-opened ones fall back to their creation time.
    public static func rankForGlance(_ workspaces: [Workspace], visits: [WorkspaceVisit], openTodoWorkspaceIds: [String?],
                                     limit: Int) -> [GlanceRow] {
        var lastOpened: [String: String] = [:]
        for v in visits where lastOpened[v.workspaceId].map({ v.startedAt > $0 }) ?? true { lastOpened[v.workspaceId] = v.startedAt }
        var open: [String: Int] = [:]
        for case let id? in openTodoWorkspaceIds { open[id, default: 0] += 1 }
        let rows = workspaces.filter { $0.archivedAt == nil }.map {
            GlanceRow(workspace: $0, lastOpenedAt: lastOpened[$0.id], openActions: open[$0.id] ?? 0)
        }.stableSorted { compare($1.lastOpenedAt ?? $1.workspace.createdAt, $0.lastOpenedAt ?? $0.workspace.createdAt) }
        return Array(rows.prefix(max(limit, 0)))
    }

    // MARK: Stats

    private static func percent(_ part: Int, _ total: Int) -> Int { total == 0 ? 0 : jsRound(Double(part) / Double(total) * 100) }

    public struct TaskProgress: Sendable, Hashable {
        public let completed, percent: Int
        public init(completed: Int, percent: Int) { self.completed = completed; self.percent = percent }
    }
    public static func taskProgress(_ todos: [Todo]) -> TaskProgress {
        let done = todos.filter { $0.completedAt != nil }.count
        return TaskProgress(completed: done, percent: percent(done, todos.count))
    }

    public struct SourceFootprint: Sendable, Hashable {
        /// e.g. "2 papers · 1 data"
        public let breakdown: String
        public let percent: Int
        public init(breakdown: String, percent: Int) { self.breakdown = breakdown; self.percent = percent }
    }
    /// Open sources by kind, and the share that have a kind.
    public static func sourceFootprint(_ all: [WorkspaceLink]) -> SourceFootprint {
        let links = all.filter(isOpenLink)
        let breakdown = sourceKinds.compactMap { kind -> String? in
            let n = links.filter { $0.kind == kind.id }.count
            return n > 0 ? "\(n) \(kind.label.lowercased())\(n == 1 ? "" : "s")" : nil
        }.joined(separator: " · ")
        return SourceFootprint(breakdown: breakdown, percent: percent(links.filter { $0.kind != "other" }.count, links.count))
    }

    public struct SourceCoupling: Sendable, Hashable {
        public let coupled, percent: Int
        public init(coupled: Int, percent: Int) { self.coupled = coupled; self.percent = percent }
    }
    /// Share of actions attached to at least one source.
    public static func sourceCoupling(_ todos: [Todo], _ linkTodos: [WorkspaceLinkTodo]) -> SourceCoupling {
        let ids = Set(linkTodos.map(\.todoId))
        let n = todos.filter { ids.contains($0.id) }.count
        return SourceCoupling(coupled: n, percent: percent(n, todos.count))
    }

    /// Share of log entries written in the last 7 days.
    public static func recentLogShare(_ notes: [WorkspaceNote], now: Date) -> Int {
        let cutoff = now.addingTimeInterval(-7 * 86_400)
        return percent(notes.filter { Instant.parse($0.createdAt).map { $0 >= cutoff } ?? false }.count, notes.count)
    }

    // MARK: Completed sources

    /// A just-ticked source stays in the main list this long.
    public static let recentlyCompletedSeconds: TimeInterval = 5
    public static func isOpenLink(_ link: WorkspaceLink) -> Bool { link.completedAt?.isEmpty != false }

    public struct Partition: Sendable, Hashable {
        public var open, completed: [WorkspaceLink]
        public init(open: [WorkspaceLink], completed: [WorkspaceLink]) { self.open = open; self.completed = completed }
    }
    public static func partitionLinks(_ links: [WorkspaceLink], recent: Set<String> = []) -> Partition {
        Partition(open: links.filter { isOpenLink($0) || recent.contains($0.id) },
                  completed: links.filter { !isOpenLink($0) && !recent.contains($0.id) })
    }

    // MARK: Readings

    public static let maxWeek = 52
    private static let minWeekOptions = 12

    public static func isReading(_ link: WorkspaceLink) -> Bool {
        link.isReading || link.week != nil || link.sessionUid?.isEmpty == false
    }
    public struct Split: Sendable, Hashable {
        public var sources, readings: [WorkspaceLink]
        public init(sources: [WorkspaceLink], readings: [WorkspaceLink]) { self.sources = sources; self.readings = readings }
    }
    public static func splitReadings(_ links: [WorkspaceLink]) -> Split {
        Split(sources: links.filter { !isReading($0) }, readings: links.filter(isReading))
    }

    public struct ReadingProgress: Sendable, Hashable {
        public let done, total, percent: Int
        public init(done: Int = 0, total: Int = 0, percent: Int = 0) { self.done = done; self.total = total; self.percent = percent }
    }
    public static func readingProgress(_ readings: [WorkspaceLink]) -> ReadingProgress {
        let done = readings.filter { !isOpenLink($0) }.count
        return ReadingProgress(done: done, total: readings.count, percent: percent(done, readings.count))
    }

    public struct WeekGroup: Sendable, Hashable, Identifiable {
        public var week: Int
        public var links: [WorkspaceLink]
        public var progress: ReadingProgress
        public var id: Int { week }
        public init(week: Int, links: [WorkspaceLink], progress: ReadingProgress) {
            self.week = week; self.links = links; self.progress = progress
        }
    }
    /// Readings by week (ascending), each in position order.
    public static func groupByWeek(_ readings: [WorkspaceLink]) -> [WeekGroup] {
        var byWeek: [Int: [WorkspaceLink]] = [:]
        for r in readings { if let w = r.week { byWeek[w, default: []].append(r) } }
        return byWeek.keys.sorted().map { week in
            let sorted = byWeek[week]!.stableSorted { $0.position - $1.position }
            return WeekGroup(week: week, links: sorted, progress: readingProgress(sorted))
        }
    }
    /// The latest week with readings.
    public static func defaultWeek(_ readings: [WorkspaceLink]) -> Int {
        let latest = readings.reduce(0) { max($0, $1.week ?? 0) }
        return latest == 0 ? 1 : latest
    }
    public static func weekOptions(_ readings: [WorkspaceLink]) -> [Int] {
        let latest = readings.reduce(0) { max($0, $1.week ?? 0) }
        return Array(1...min(maxWeek, max(minWeekOptions, latest + 1)))
    }

    // MARK: Study time

    public static let quickMinutes = [15, 30, 45, 60, 90, 120, 180]
    public static let maxMinutesPerEntry = 1440

    /// 45 → "45m", 60 → "1h", 105 → "1h 45m".
    public static func formatMinutes(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return "\(m)m" }
        return m == 0 ? "\(h)h" : "\(h)h \(m)m"
    }

    /// "50", "50m", "1:35", "1h35", "1h 35m", "1.5h", "2h" → 1...1440 minutes, else nil.
    public static func parseMinutesInput(_ raw: String) -> Int? {
        let text = JSRegex(#"\s+"#).replacingAll(raw.jsTrimmed.lowercased(), with: "")
        if text.isEmpty { return nil }
        var minutes: Double?
        if let clock = JSRegex(#"^(\d+):(\d{1,2})$"#).exec(text) {
            if let h = clock[1].flatMap({ Double($0) }), let m = clock[2].flatMap({ Double($0) }), m < 60 { minutes = h * 60 + m }
        } else if let hm = JSRegex(#"^(?:(\d+(?:\.\d+)?)h)?(?:(\d+)m?)?$"#).exec(text), hm[1] != nil || hm[2] != nil {
            let h = hm[1].flatMap { Double($0) } ?? 0, m = hm[2].flatMap { Double($0) } ?? 0
            minutes = (h * 60 + m + 0.5).rounded(.down)
        }
        guard let minutes, minutes >= 1, minutes <= Double(maxMinutesPerEntry) else { return nil }
        return Int(minutes)
    }

    public static func totalMinutes(_ logs: [WorkspaceTimeLog]) -> Int { logs.reduce(0) { $0 + $1.minutes } }

    public struct TimeSummary: Sendable, Hashable {
        public var thisWeek, lastWeek, total: Int
        /// Distinct days with time logged this week.
        public var daysThisWeek: Int
        public init(thisWeek: Int, lastWeek: Int, total: Int, daysThisWeek: Int) {
            self.thisWeek = thisWeek; self.lastWeek = lastWeek; self.total = total; self.daysThisWeek = daysThisWeek
        }
    }
    public static func timeSummary(_ logs: [WorkspaceTimeLog], now: Date) -> TimeSummary {
        let week = LondonDay.week(now)
        let previous = LondonDay.week(now.addingTimeInterval(-7 * 86_400))
        let current = logs.filter { week.contains($0.day) }
        return TimeSummary(thisWeek: totalMinutes(current), lastWeek: totalMinutes(logs.filter { previous.contains($0.day) }),
                           total: totalMinutes(logs), daysThisWeek: Set(current.map(\.day)).count)
    }
    /// This week against the weekly target, or against last week with no target. 0...100.
    public static func weekRingPercent(_ summary: TimeSummary, target: Int?) -> Int {
        let goal = target ?? summary.lastWeek
        if goal == 0 { return summary.thisWeek > 0 ? 100 : 0 }
        return min(100, jsRound(Double(summary.thisWeek) / Double(goal) * 100))
    }
    /// This week's entries, newest day first, then newest entry.
    public static func entriesThisWeek(_ logs: [WorkspaceTimeLog], now: Date) -> [WorkspaceTimeLog] {
        let week = LondonDay.week(now)
        return logs.filter { week.contains($0.day) }.stableSorted { a, b in
            let c = compare(b.day, a.day)
            return c != 0 ? c : compare(b.createdAt, a.createdAt)
        }
    }

    // MARK: Study progress

    public struct StudyProgress: Sendable, Hashable {
        public var readings: ReadingProgress
        public var minutesThisWeek: Int
        public init(readings: ReadingProgress = .init(), minutesThisWeek: Int = 0) {
            self.readings = readings; self.minutesThisWeek = minutesThisWeek
        }
    }
    /// Reading progress and this week's minutes per workspace id.
    public static func studyProgressByWorkspace(readings: [WorkspaceLink], logsThisWeek: [WorkspaceTimeLog]) -> [String: StudyProgress] {
        let byWorkspace = Dictionary(grouping: readings, by: \.workspaceId)
        var minutes: [String: Int] = [:]
        for log in logsThisWeek { minutes[log.workspaceId, default: 0] += log.minutes }
        return Dictionary(uniqueKeysWithValues: Set(byWorkspace.keys).union(minutes.keys).map {
            ($0, StudyProgress(readings: readingProgress(byWorkspace[$0] ?? []), minutesThisWeek: minutes[$0] ?? 0))
        })
    }
}
