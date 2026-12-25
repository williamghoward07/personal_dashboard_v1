import Foundation

/// The fixed list of periods Find and Ask understand. The model (or the local parser) picks one;
/// the dates are worked out here (lib/search/time-window.ts).
public enum TimeWindow: String, Codable, Sendable, Hashable, CaseIterable {
    case today, yesterday, tomorrow
    case thisWeek = "this_week", lastWeek = "last_week", nextWeek = "next_week"
    case thisMonth = "this_month", lastMonth = "last_month", thisYear = "this_year"
    case last7Days = "last_7_days", last30Days = "last_30_days", next7Days = "next_7_days"

    public struct Resolved: Sendable, Hashable {
        public let window: TimeWindow
        public let startDateKey: String
        /// Exclusive.
        public let endDateKey: String
        /// e.g. "this month (1–30 Nov 2026)"
        public let label: String
        public init(window: TimeWindow, startDateKey: String, endDateKey: String, label: String) {
            self.window = window; self.startDateKey = startDateKey; self.endDateKey = endDateKey; self.label = label
        }
    }

    private static let phrases: [(TimeWindow, String)] = [
        (.last7Days, #"\b(?:last|past)\s+7\s+days\b|\bpast\s+week\b"#),
        (.last30Days, #"\b(?:last|past)\s+30\s+days\b|\bpast\s+month\b"#),
        (.next7Days, #"\bnext\s+7\s+days\b|\bcoming\s+week\b"#),
        (.today, #"\btoday\b|\btonight\b"#),
        (.yesterday, #"\byesterday\b"#),
        (.tomorrow, #"\btomorrow\b"#),
        (.thisWeek, #"\bthis\s+week\b"#),
        (.lastWeek, #"\blast\s+week\b"#),
        (.nextWeek, #"\bnext\s+week\b"#),
        (.thisMonth, #"\bthis\s+month\b"#),
        (.lastMonth, #"\blast\s+month\b"#),
        (.thisYear, #"\bthis\s+year\b"#),
    ]

    /// Finds the earliest time phrase and returns the query without it.
    public static func parse(_ query: String) -> (window: TimeWindow?, rest: String) {
        var best: (window: TimeWindow, range: Range<String.Index>)?
        for (window, pattern) in phrases {
            guard let r = query.range(of: pattern, options: [.regularExpression, .caseInsensitive]) else { continue }
            if best == nil || r.lowerBound < best!.range.lowerBound { best = (window, r) }
        }
        guard let best else { return (nil, query) }
        let rest = "\(query[..<best.range.lowerBound]) \(query[best.range.upperBound...])"
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return (best.window, rest)
    }

    public func resolve(now: Date) -> Resolved {
        let today = LondonDay.key(now), monday = LondonDay.monday(of: today)
        let year = Int(today.prefix(4))!, month = Int(today.dropFirst(5).prefix(2))!
        func day(_ n: Int) -> String { LondonDay.shift(today, n) }
        func week(_ n: Int) -> (String, String) { (LondonDay.shift(monday, n), LondonDay.shift(monday, n + 7)) }
        func monthRange(_ y: Int, _ m: Int) -> (String, String) {
            let r = LondonDay.month(year: y, month: m)
            return (r.startKey, r.endKey)
        }
        let (start, end): (String, String) = switch self {
        case .today: (today, day(1))
        case .yesterday: (day(-1), today)
        case .tomorrow: (day(1), day(2))
        case .thisWeek: week(0)
        case .lastWeek: week(-7)
        case .nextWeek: week(7)
        case .thisMonth: monthRange(year, month)
        case .lastMonth: month == 1 ? monthRange(year - 1, 12) : monthRange(year, month - 1)
        case .thisYear: (LondonDay.key(year: year, month: 1, day: 1), LondonDay.key(year: year + 1, month: 1, day: 1))
        case .last7Days: (day(-6), day(1))
        case .last30Days: (day(-29), day(1))
        case .next7Days: (today, day(7))
        }
        let label = "\(rawValue.replacing("_", with: " ")) (\(Self.rangeText(start, end)))"
        return Resolved(window: self, startDateKey: start, endDateKey: end, label: label)
    }

    /// Inclusive human range from a start key and an exclusive end key.
    private static func rangeText(_ startKey: String, _ endKey: String) -> String {
        guard let s = EnglishDate.parts(startKey), let e = EnglishDate.parts(LondonDay.shift(endKey, -1)) else { return "" }
        let sm = EnglishDate.abbrev(s.month), em = EnglishDate.abbrev(e.month)
        if s.year != e.year { return "\(s.day) \(sm) \(s.year) – \(e.day) \(em) \(e.year)" }
        if s.month != e.month { return "\(s.day) \(sm) – \(e.day) \(em) \(s.year)" }
        if s.day != e.day { return "\(s.day)–\(e.day) \(sm) \(s.year)" }
        return "\(s.day) \(sm) \(s.year)"
    }

    /// "Today is Monday 16 November 2026 (2026-11-16), Europe/London."
    public static func todayLine(now: Date) -> String {
        let key = LondonDay.key(now), p = EnglishDate.parts(key)!
        return "Today is \(EnglishDate.weekday(p.weekday)) \(p.day) \(EnglishDate.month(p.month)) \(p.year) (\(key)), Europe/London."
    }
}
