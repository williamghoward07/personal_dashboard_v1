import Foundation

/// ISO timestamps as the database and the site write them.
public enum Instant {
    /// Accepts fractional seconds of any length, `Z` or an offset, and a bare day (midnight UTC, as JavaScript reads it).
    public static func parse(_ value: String?) -> Date? {
        guard var s = value?.trimmingCharacters(in: .whitespaces), s.count >= 10 else { return nil }
        if s.count == 10 { s += "T00:00:00Z" }
        s = s.replacingOccurrences(of: " ", with: "T")
        var fraction = 0.0
        if let dot = s.firstIndex(of: ".") {
            let end = s[s.index(after: dot)...].firstIndex { !$0.isNumber } ?? s.endIndex
            fraction = Double("0" + s[dot..<end]) ?? 0
            s.removeSubrange(dot..<end)
        }
        if let t = s.firstIndex(of: "T") {
            let time = s[s.index(after: t)...]
            if let zone = time.firstIndex(where: { "Z+-".contains($0) }) {
                if s[t..<zone].count == 6 { s.insert(contentsOf: ":00", at: zone) }   // HH:mm without seconds
            } else { s += (time.count == 5 ? ":00" : "") + "Z" }
            if s.last != "Z", let sign = s.lastIndex(where: { "+-".contains($0) }), s[sign...].count == 3 { s += ":00" }   // Postgres "+00"
        }
        return (try? Date(s, strategy: .iso8601))?.addingTimeInterval(fraction)
    }

    /// "2026-12-24T18:30:00.000Z", exactly as `Date.toISOString()`.
    public static func string(_ date: Date) -> String {
        let ms = Int((date.timeIntervalSince1970 * 1000).rounded())
        let whole = Date(timeIntervalSince1970: Double(ms.flooredDiv(1000)))
        return whole.formatted(.iso8601).dropLast() + String(format: ".%03dZ", ms - ms.flooredDiv(1000) * 1000)
    }
    public static func now() -> String { string(Date()) }
}

extension Int {
    func flooredDiv(_ d: Int) -> Int { self >= 0 ? self / d : -((-self + d - 1) / d) }
}

/// Calendar days in Europe/London, as "YYYY-MM-DD" keys (lib/google/london-day.ts). Keys compare in date order.
public enum LondonDay {
    public static let zone = TimeZone(identifier: "Europe/London")!
    /// Monday-first Gregorian calendar in London time.
    public static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = zone; c.firstWeekday = 2; c.minimumDaysInFirstWeek = 4; c.locale = Locale(identifier: "en_GB")
        return c
    }()

    public static func key(_ date: Date = Date()) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return key(year: c.year!, month: c.month!, day: c.day!)
    }
    /// The London day of a timestamp, or of a bare day key.
    public static func key(of value: String) -> String? { value.count == 10 ? value : Instant.parse(value).map { key($0) } }
    public static func key(year: Int, month: Int, day: Int) -> String { String(format: "%04d-%02d-%02d", year, month, day) }

    /// Strictly "YYYY-MM-DD" and a real day.
    public static func isKey(_ value: String?) -> Bool {
        guard let value, value.count == 10, let d = start(value) else { return false }
        return key(d) == value
    }
    /// Midnight London time at the start of the day.
    public static func start(_ key: String) -> Date? { date(key, "00:00") }
    /// A London wall-clock time on a day.
    public static func date(_ key: String, _ time: String) -> Date? {
        let d = key.split(separator: "-", omittingEmptySubsequences: false).map { Int($0) }, t = time.split(separator: ":").map { Int($0) }
        guard d.count == 3, t.count >= 2, let y = d[0], let m = d[1], let day = d[2], let h = t[0], let min = t[1] else { return nil }
        return calendar.date(from: DateComponents(year: y, month: m, day: day, hour: h, minute: min))
    }
    public static func shift(_ key: String, _ days: Int) -> String {
        guard let noon = date(key, "12:00"), let d = calendar.date(byAdding: .day, value: days, to: noon) else { return key }
        return self.key(d)
    }
    /// Whole days from `a` to `b`.
    public static func days(from a: String, to b: String) -> Int {
        guard let x = date(a, "12:00"), let y = date(b, "12:00") else { return 0 }
        return Int((y.timeIntervalSince(x) / 86_400).rounded())
    }
    /// 1 = Monday ... 7 = Sunday.
    public static func isoWeekday(_ key: String) -> Int {
        guard let d = date(key, "12:00") else { return 1 }
        return (calendar.component(.weekday, from: d) + 5) % 7 + 1
    }
    public static func monday(of key: String) -> String { shift(key, 1 - isoWeekday(key)) }
    /// "HH:mm" in London.
    public static func time(_ date: Date) -> String {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", c.hour!, c.minute!)
    }

    /// UTC instants and day keys for a range; both ends exclusive at the top (LondonDateRange).
    public struct Range: Sendable, Hashable {
        public let startKey: String, endKey: String
        public init(startKey: String, endKey: String) { self.startKey = startKey; self.endKey = endKey }
        public var start: Date { LondonDay.start(startKey) ?? .distantPast }
        public var end: Date { LondonDay.start(endKey) ?? .distantFuture }
        public var timeMin: String { Instant.string(start) }
        public var timeMax: String { Instant.string(end) }
        public func contains(_ key: String) -> Bool { key >= startKey && key < endKey }
    }
    public static func day(_ now: Date = Date()) -> Range { let k = key(now); return Range(startKey: k, endKey: shift(k, 1)) }
    public static func week(_ now: Date = Date()) -> Range { let m = monday(of: key(now)); return Range(startKey: m, endKey: shift(m, 7)) }
    public static func month(year: Int, month: Int) -> Range {
        Range(startKey: key(year: year, month: month, day: 1),
              endKey: month == 12 ? key(year: year + 1, month: 1, day: 1) : key(year: year, month: month + 1, day: 1))
    }
}
