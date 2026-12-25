import Foundation

/// A Google Calendar event, as lib/google/calendar.ts returns it. All-day `end` is exclusive.
public struct CalendarEvent: Codable, Sendable, Hashable, Identifiable {
    public var id, title: String
    public var allDay: Bool
    public var start: String
    public var end: String?
    public init(id: String, title: String, allDay: Bool, start: String, end: String? = nil) {
        self.id = id; self.title = title; self.allDay = allDay; self.start = start; self.end = end
    }
}

/// Bucketing events into days and laying out the hour grid (app/components/calendar).
public enum CalendarLogic {
    // MARK: Items the caller supplies

    /// A timetable session, or a Google event with prep tracked. The caller titles it.
    public struct Session: Sendable, Hashable {
        public var uid, title, start: String
        public var end: String?
        public init(uid: String, title: String, start: String, end: String? = nil) {
            self.uid = uid; self.title = title; self.start = start; self.end = end
        }
    }
    /// A Blackboard work item. Only `assignment` and `key_date` ones with a day are shown.
    public struct Deadline: Sendable, Hashable {
        public var id, title, source: String
        public var dueOn: String?
        public init(id: String, title: String, source: String, dueOn: String?) {
            self.id = id; self.title = title; self.source = source; self.dueOn = dueOn
        }
        public var isShown: Bool { (source == "assignment" || source == "key_date") && dueOn != nil }
    }
    public struct Activity: Sendable, Hashable {
        public var id, activityType, occurredAt: String
        public var durationMinutes: Int?
        public init(id: String, activityType: String, occurredAt: String, durationMinutes: Int? = nil) {
            self.id = id; self.activityType = activityType; self.occurredAt = occurredAt; self.durationMinutes = durationMinutes
        }
    }

    /// One event on one day of its span.
    public struct EventDay: Sendable, Hashable {
        public var id, title: String
        public var allDay: Bool
        /// Only on the first day of a timed event.
        public var start, end: String?
        public var spanStartKey, spanEndKey: String
        public init(id: String, title: String, allDay: Bool, start: String? = nil, end: String? = nil,
                    spanStartKey: String, spanEndKey: String) {
            self.id = id; self.title = title; self.allDay = allDay; self.start = start; self.end = end
            self.spanStartKey = spanStartKey; self.spanEndKey = spanEndKey
        }
    }

    public enum DayItem: Sendable, Hashable, Identifiable {
        case calendar(EventDay)
        case task(CourseworkTask)
        case activity(Activity)
        case deadline(Deadline)
        case routine(RoutineInstance)
        case session(Session)

        public var id: String {
            switch self {
            case .calendar(let e): e.id
            case .task(let t): t.id
            case .activity(let a): a.id
            case .deadline(let d): d.id
            case .routine(let r): r.id
            case .session(let s): s.uid
            }
        }
        public var title: String {
            switch self {
            case .calendar(let e): e.title
            case .task(let t): t.title ?? ""
            case .activity(let a):
                a.durationMinutes.map { $0 == 0 ? a.activityType : "\(a.activityType) — \($0)m" } ?? a.activityType
            case .deadline(let d): d.title
            case .routine(let r): r.routineName
            case .session(let s): s.title
            }
        }
        /// Nil for anything without a time of day.
        public var start: String? {
            switch self {
            case .calendar(let e): e.start
            case .routine(let r): r.startAt
            case .session(let s): s.start
            case .task, .activity, .deadline: nil
            }
        }
    }

    public struct Span: Sendable, Hashable, Identifiable {
        public var id, title, startKey: String
        /// Inclusive.
        public var endKey: String
        public init(id: String, title: String, startKey: String, endKey: String) {
            self.id = id; self.title = title; self.startKey = startKey; self.endKey = endKey
        }
    }

    // MARK: Days

    private static func dayKey(_ iso: String) -> String { LondonDay.key(of: iso) ?? String(iso.prefix(10)) }

    /// The London days an event occupies, inclusive.
    public static func span(of event: CalendarEvent) -> Span {
        let startKey = event.allDay ? String(event.start.prefix(10)) : dayKey(event.start)
        var endKey = startKey
        if let end = event.end, !end.isEmpty {
            if event.allDay {
                endKey = LondonDay.shift(String(end.prefix(10)), -1)
            } else {
                // Ending exactly at London midnight doesn't occupy that day.
                let atMidnight = Instant.parse(end).map { LondonDay.start(LondonDay.key($0)) == $0 } ?? false
                endKey = LondonDay.shift(dayKey(end), atMidnight ? -1 : 0)
            }
        }
        return Span(id: event.id, title: event.title, startKey: startKey, endKey: max(startKey, endKey))
    }

    private static func keys(_ from: String, _ to: String) -> [String] {
        Array(sequence(first: from) { $0 < to ? LondonDay.shift($0, 1) : nil })
    }

    /// Everything on each day, untimed items first, then by start.
    /// `tracked` returns the session for a Google event with prep tracked, else nil.
    public static func groupItemsByDate(
        events: [CalendarEvent], tasks: [CourseworkTask] = [], activities: [Activity] = [],
        routineInstances: [RoutineInstance] = [], timetable: [Session] = [],
        tracked: (CalendarEvent) -> Session? = { _ in nil }, deadlines: [Deadline] = []
    ) -> [String: [DayItem]] {
        var byDate: [String: [DayItem]] = [:]
        // A scheduled routine also writes a Google event; show it once.
        let routineEventIds = Set(routineInstances.map(\.googleEventId))
        for event in events where !routineEventIds.contains(event.id) {
            let s = span(of: event)
            // Only a same-day timed event becomes a session; the rest stay bars.
            if !event.allDay, s.startKey == s.endKey, let session = tracked(event) {
                byDate[s.startKey, default: []].append(.session(session))
                continue
            }
            for key in keys(s.startKey, s.endKey) {
                let timed = !event.allDay && key == s.startKey
                byDate[key, default: []].append(.calendar(EventDay(
                    id: event.id, title: event.title, allDay: event.allDay, start: timed ? event.start : nil,
                    end: timed ? event.end : nil, spanStartKey: s.startKey, spanEndKey: s.endKey)))
            }
        }
        for task in tasks {
            if let due = task.dueDate, !due.isEmpty { byDate[due, default: []].append(.task(task)) }
        }
        for a in activities { byDate[dayKey(a.occurredAt), default: []].append(.activity(a)) }
        for r in routineInstances { byDate[dayKey(r.startAt), default: []].append(.routine(r)) }
        for s in timetable { byDate[dayKey(s.start), default: []].append(.session(s)) }
        for d in deadlines where d.isShown { byDate[d.dueOn!, default: []].append(.deadline(d)) }
        return byDate.mapValues { items in
            items.stableSorted { a, b in
                switch (a.start, b.start) {
                case (nil, nil): 0
                case (nil, _): -1
                case (_, nil): 1
                case (let x?, let y?): compare(x, y)
                }
            }
        }
    }

    /// All-day and multi-day events, drawn as bars across the grid.
    public static func barSpans(_ events: [CalendarEvent]) -> [Span] {
        events.compactMap { e in
            let s = span(of: e)
            return e.allDay || s.startKey != s.endKey ? s : nil
        }
    }

    /// Already drawn as a bar, so left out of the per-day list.
    public static func isBarRendered(_ item: DayItem) -> Bool {
        if case .calendar(let e) = item { e.allDay || e.spanStartKey != e.spanEndKey } else { false }
    }

    /// The chronologically first candidate. A bare day sorts before a timed item on that day.
    public static func nextUpcoming<T>(_ candidates: [T], sortKey: (T) -> String) -> T? {
        candidates.min { sortKey($0) < sortKey($1) }
    }

    // MARK: Wording

    /// "Monday 16 November".
    public static func formatDayHeading(_ key: String) -> String {
        guard let p = EnglishDate.parts(key) else { return key }
        return "\(EnglishDate.weekday(p.weekday)) \(p.day) \(EnglishDate.month(p.month))"
    }
    /// "16 Nov".
    public static func formatSpanEnd(_ key: String) -> String {
        guard let p = EnglishDate.parts(key) else { return key }
        return "\(p.day) \(EnglishDate.intlShort(p.month))"
    }
    /// "HH:mm" in London.
    public static func formatTime(_ iso: String) -> String { Instant.parse(iso).map(LondonDay.time) ?? "" }

    // MARK: Hour grid

    public static let minutesPerDay = 24 * 60
    public static let gutterWidth = 44.0
    public static let maxPointsPerMinute = 4.0
    public static let defaultPointsPerMinute = 1.2
    public static let zoomStep = 1.25
    public static let minPillHeight = 20.0
    public static let twoLinePillHeight = 36.0

    /// How many lines a pill's title may wrap to once the time line is taken.
    public static func pillTitleLines(height: Double) -> Int { max(1, Int(((height - 4 - 16) / 16).rounded(.down))) }

    /// London minutes since midnight, clamped to the day.
    public static func minutesSinceLondonMidnight(_ iso: String) -> Int {
        guard let date = Instant.parse(iso) else { return 0 }
        let c = LondonDay.calendar.dateComponents([.hour, .minute], from: date)
        return min(minutesPerDay, max(0, c.hour! * 60 + c.minute!))
    }

    public static func pillHeight(start: Int, end: Int, pointsPerMinute: Double) -> Double {
        max(minPillHeight, Double(end - start) * pointsPerMinute)
    }
    /// Where a pill visually ends, in minutes: short events are drawn taller than they are.
    public static func visualEndMinutes(start: Int, end: Int, pointsPerMinute: Double) -> Double {
        Double(start) + pillHeight(start: start, end: end, pointsPerMinute: pointsPerMinute) / pointsPerMinute
    }
    public static func gridHeight(pointsPerMinute: Double) -> Double { Double(minutesPerDay) * pointsPerMinute }

    /// Today opens a little before now; other days at 07:00.
    public static func defaultScrollMinutes(isToday: Bool, nowMinutes: Int) -> Int {
        isToday ? max(0, (nowMinutes - 90).flooredDiv(60) * 60) : 7 * 60
    }

    public struct TimedRange: Sendable, Hashable {
        public let startMinutes, endMinutes: Int
        public init(startMinutes: Int, endMinutes: Int) { self.startMinutes = startMinutes; self.endMinutes = endMinutes }
    }

    /// For events and sessions. No end means 30 minutes; never shorter than 15; an end past midnight runs to the bottom.
    public static func timedRange(start: String, end: String?) -> TimedRange {
        let s = minutesSinceLondonMidnight(start)
        let raw = end.flatMap { $0.isEmpty ? nil : minutesSinceLondonMidnight($0) } ?? s + 30
        return TimedRange(startMinutes: s, endMinutes: min(minutesPerDay, max(s + 15, raw)))
    }
    public static func timedRange(start: String, durationMinutes: Int) -> TimedRange {
        let s = minutesSinceLondonMidnight(start)
        return TimedRange(startMinutes: s, endMinutes: min(minutesPerDay, s + durationMinutes))
    }
    /// Nil for untimed and all-day items, which don't go on the hour grid.
    public static func timedRange(of item: DayItem) -> TimedRange? {
        switch item {
        case .calendar(let e): e.allDay ? nil : e.start.map { timedRange(start: $0, end: e.end) }
        case .routine(let r): timedRange(start: r.startAt, durationMinutes: r.durationMinutes)
        case .session(let s): timedRange(start: s.start, end: s.end)
        case .task, .activity, .deadline: nil
        }
    }

    public struct Block: Sendable, Hashable, Identifiable {
        public var id: String
        public var startMinutes: Double
        public var endMinutes: Double
        public init(id: String, startMinutes: Double, endMinutes: Double) {
            self.id = id; self.startMinutes = startMinutes; self.endMinutes = endMinutes
        }
    }
    public struct BlockLayout: Sendable, Hashable, Identifiable {
        public let id: String
        public let column, columnCount: Int
        public init(id: String, column: Int, columnCount: Int) { self.id = id; self.column = column; self.columnCount = columnCount }
    }

    /// Side-by-side columns for overlapping blocks; each cluster shares its own column count.
    public static func layoutOverlappingBlocks(_ input: [Block]) -> [BlockLayout] {
        let blocks = input.stableSorted {
            let c = compare($0.startMinutes, $1.startMinutes)
            return c == 0 ? compare($0.endMinutes, $1.endMinutes) : c
        }
        var layouts: [BlockLayout] = [], cluster: [Block] = [], clusterEnd = -Double.infinity
        func flush() {
            var ends: [Double] = [], assigned: [(String, Int)] = []
            for block in cluster {
                let column = ends.firstIndex { $0 <= block.startMinutes } ?? ends.count
                if column == ends.count { ends.append(block.endMinutes) } else { ends[column] = block.endMinutes }
                assigned.append((block.id, column))
            }
            layouts += assigned.map { BlockLayout(id: $0.0, column: $0.1, columnCount: ends.count) }
            cluster = []
        }
        for block in blocks {
            if !cluster.isEmpty && block.startMinutes >= clusterEnd { flush(); clusterEnd = -.infinity }
            cluster.append(block)
            clusterEnd = max(clusterEnd, block.endMinutes)
        }
        flush()
        return layouts
    }
}
