import Foundation

/// Randomised time-blocking of today's items into free gaps (lib/timeblock).
/// Minutes count from today's London midnight and can pass 1440 (after midnight).
public enum TimeBlocks {
    public static let defaultBlockMinutes = 30
    public static let minBlockMinutes = 5
    private static let minutesPerDay = 1440

    public struct Interval: Codable, Sendable, Hashable {
        public var startMinutes, endMinutes: Int
        public init(startMinutes: Int, endMinutes: Int) { self.startMinutes = startMinutes; self.endMinutes = endMinutes }
    }
    public struct Busy: Codable, Sendable, Hashable, Identifiable {
        public var id, title: String
        public var startMinutes, endMinutes: Int
        public init(id: String, title: String, startMinutes: Int, endMinutes: Int) {
            self.id = id; self.title = title; self.startMinutes = startMinutes; self.endMinutes = endMinutes
        }
    }
    /// A typed-in anchor for this run only, never written to the calendar.
    public struct KeyEvent: Codable, Sendable, Hashable {
        public var title, startTime, endTime: String
        public init(title: String, startTime: String, endTime: String) {
            self.title = title; self.startTime = startTime; self.endTime = endTime
        }
    }
    public enum Source: String, Codable, Sendable, Hashable { case todo, educationTask = "education_task" }
    public struct Candidate: Codable, Sendable, Hashable, Identifiable {
        public var id: String
        public var source: Source
        public var title: String
        public init(id: String, source: Source, title: String) { self.id = id; self.source = source; self.title = title }
    }
    public struct Placed: Codable, Sendable, Hashable, Identifiable {
        public var candidate: Candidate
        public var startMinutes, endMinutes: Int
        /// The furthest a duration edit can reach.
        public var gapEndMinutes: Int
        public var id: String { candidate.id }
        public init(candidate: Candidate, startMinutes: Int, endMinutes: Int, gapEndMinutes: Int) {
            self.candidate = candidate; self.startMinutes = startMinutes; self.endMinutes = endMinutes
            self.gapEndMinutes = gapEndMinutes
        }
    }
    public struct Placement: Codable, Sendable, Hashable {
        public var placed: [Placed]
        public var unplaced: [Candidate]
        public init(placed: [Placed], unplaced: [Candidate]) { self.placed = placed; self.unplaced = unplaced }
    }

    /// Pass rows already narrowed to what is due.
    public static func candidates(todos: [Todo], educationTasks: [EducationTask]) -> [Candidate] {
        todos.map { Candidate(id: $0.id, source: .todo, title: $0.title) }
            + educationTasks.map { Candidate(id: $0.id, source: .educationTask, title: $0.title) }
    }

    /// The free time inside `window`.
    public static func freeGaps(in window: Interval, busy: [Busy]) -> [Interval] {
        let clipped = busy
            .map { Interval(startMinutes: max($0.startMinutes, window.startMinutes),
                            endMinutes: min($0.endMinutes, window.endMinutes)) }
            .filter { $0.startMinutes < $0.endMinutes }
            .stableSorted { compare($0.startMinutes, $1.startMinutes) }
        var gaps: [Interval] = [], cursor = window.startMinutes
        for i in clipped {
            if i.startMinutes > cursor { gaps.append(Interval(startMinutes: cursor, endMinutes: i.startMinutes)) }
            cursor = max(cursor, i.endMinutes)
        }
        if cursor < window.endMinutes { gaps.append(Interval(startMinutes: cursor, endMinutes: window.endMinutes)) }
        return gaps
    }

    /// Greedy first fit, in the order given. What fits nowhere is returned as `unplaced`.
    public static func place(_ items: [Candidate], into gaps: [Interval], durationMinutes: Int) -> Placement {
        var cursors = gaps.map(\.startMinutes), placed: [Placed] = [], unplaced: [Candidate] = []
        for item in items {
            guard let i = gaps.indices.first(where: { cursors[$0] + durationMinutes <= gaps[$0].endMinutes }) else {
                unplaced.append(item); continue
            }
            placed.append(Placed(candidate: item, startMinutes: cursors[i], endMinutes: cursors[i] + durationMinutes,
                                 gapEndMinutes: gaps[i].endMinutes))
            cursors[i] += durationMinutes
        }
        return Placement(placed: placed, unplaced: unplaced)
    }

    /// Fisher-Yates.
    public static func shuffle<T>(_ items: [T], using rng: inout some RandomNumberGenerator) -> [T] {
        var out = items
        for i in stride(from: out.count - 1, to: 0, by: -1) { out.swapAt(i, Int.random(in: 0...i, using: &rng)) }
        return out
    }

    public static func plan(window: Interval, busy: [Busy], candidates: [Candidate], durationMinutes: Int,
                            using rng: inout some RandomNumberGenerator) -> Placement {
        let shuffled = shuffle(candidates, using: &rng)
        return place(shuffled, into: freeGaps(in: window, busy: busy), durationMinutes: durationMinutes)
    }

    // MARK: Times

    /// Minutes for "HH:mm"; nil if it isn't one.
    public static func parseHHmm(_ value: String) -> Int? {
        let p = value.split(separator: ":").map { Int($0) }
        guard p.count >= 2, let h = p[0], let m = p[1] else { return nil }
        return h * 60 + m
    }

    public static func formatHHmm(_ minutes: Int) -> String {
        let w = ((minutes % minutesPerDay) + minutesPerDay) % minutesPerDay
        return String(format: "%02d:%02d", w / 60, w % 60)
    }

    /// A bedtime at or before the wake time means after midnight.
    public static func resolveWindow(wake: String, bedtime: String) -> Interval? {
        guard let start = parseHHmm(wake), var end = parseHHmm(bedtime) else { return nil }
        if end <= start { end += minutesPerDay }
        return Interval(startMinutes: start, endMinutes: end)
    }

    public static func splitDayOffset(_ minutes: Int) -> (dayOffset: Int, time: String) {
        (minutes.flooredDiv(minutesPerDay), formatHHmm(minutes))
    }
}
