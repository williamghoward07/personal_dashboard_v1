import Foundation

// Calendar dates written in Blackboard titles, and small date-key helpers (lib/blackboard/dates.ts).

extension WorkLogic {
    public struct TitleDate: Sendable, Hashable {
        /// "YYYY-MM-DD"
        public var date: String
        /// Last day of a range ("2-6 November"), inclusive.
        public var endDate: String?
        /// "HH:mm", London wall clock. The start of a time range.
        public var time: String?
        public init(date: String, endDate: String? = nil, time: String? = nil) {
            self.date = date; self.endDate = endDate; self.time = time
        }
    }

    /// A title date and where it sits in the text, in UTF-16 units.
    public struct TitleDateMatch: Sendable, Hashable {
        public var date: String
        public var endDate, time: String?
        public var index, length: Int
        public init(date: String, endDate: String? = nil, time: String? = nil, index: Int, length: Int) {
            self.date = date; self.endDate = endDate; self.time = time; self.index = index; self.length = length
        }
    }

    // MARK: Date keys

    public static func isDateKey(_ value: String?) -> Bool {
        guard LondonDay.isKey(value), let year = Int(value!.prefix(4)) else { return false }
        return year >= 1990 && year <= 2100
    }
    public static func addDays(_ key: String, _ n: Int) -> String { LondonDay.shift(key, n) }
    public static func daysBetween(_ from: String, _ to: String) -> Int { LondonDay.days(from: from, to: to) }
    public static func mondayOf(_ key: String) -> String { LondonDay.monday(of: key) }

    /// The calendar year the academic year (Aug–Jul) containing the day starts in.
    public static func academicYearStart(_ key: String) -> Int {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return 0 }
        return p[1] >= 8 ? p[0] : p[0] - 1
    }
    public static func academicYearStart(_ date: Date) -> Int { academicYearStart(LondonDay.key(date)) }

    // MARK: Title parsing

    private static let months = ["jan": 1, "feb": 2, "mar": 3, "apr": 4, "may": 5, "jun": 6, "jul": 7, "aug": 8, "sep": 9,
                                 "sept": 9, "oct": 10, "nov": 11, "dec": 12]

    private static func monthNumber(_ word: String) -> Int? {
        var w = word.lowercased()
        if w.hasSuffix(".") { w.removeLast() }
        return months[w] ?? months[String(w.prefix(3))]
    }

    private static let month = "(?:jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sept?(?:ember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)"
    private static let ord = "(?:st|nd|rd|th)?"
    private static let dash = #"\s*[-–—]\s*"#
    private static let year = #"(?:,?\s+(\d{4}))?(?!\d)"#
    // A number straight after one of these words is a week, lecture, block… number, never a day of the
    // month. Nor is the tail of a decimal section number. (ICU needs the lookbehind's spaces bounded.)
    private static let notADay = #"(?<!\d[.,:/])(?<!(?<![A-Za-z0-9_])(?:weeks?|wks?|lectures?|lect|lec|blocks?|sessions?|seminars?|tutorials?|workshops?|practicals?|parts?|units?|topics?|chapters?|rooms?|levels?|no|number|l)\.?\s{0,20})"#

    private static let crossMonthRange = JSRegex(
        "\(notADay)\\b(\\d{1,2})\(ord)\\s+(\(month))\\.?\(year)\(dash)(\\d{1,2})\(ord)\\s+(\(month))\\b\\.?\(year)", "i")
    private static let sameMonthRange = JSRegex("\(notADay)\\b(\\d{1,2})\(ord)\(dash)(\\d{1,2})\(ord)\\s+(\(month))\\b\\.?\(year)", "i")
    private static let dayMonthRe = JSRegex("\(notADay)\\b(\\d{1,2})\(ord)(?:\\s+of)?\\s+(\(month))\\b\\.?\(year)", "i")
    // Capitalised month only, so "may 3" in prose is skipped.
    private static let monthDayRe = JSRegex(
        "\\b((?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*)\\.?\\s+(\\d{1,2})\(ord)\\b\(year)")
    // UK day-first, the same separator twice.
    private static let numeric = JSRegex(#"(?<![A-Za-z0-9_./\-])(\d{1,2})([/.\-])(\d{1,2})\2(\d{4}|\d{2})(?![A-Za-z0-9_/]|[.\-]\d)"#)
    private static let iso = JSRegex(#"(?<![A-Za-z0-9_./\-])(\d{4})-(\d{2})-(\d{2})(?![A-Za-z0-9_/]|[.\-]\d)"#)
    private static let wholeMonth = JSRegex("^\(month)$", "i")

    private struct Candidate {
        var index, length: Int
        var value: TitleDate
    }

    private static func validKey(_ year: Int, _ month: Int, _ day: Int) -> String? {
        let key = LondonDay.key(year: year, month: month, day: day)
        return isDateKey(key) ? key : nil
    }

    private static func dayMonth(_ day: String?, _ month: String?, _ explicit: String?, _ yearStart: Int) -> String? {
        // Lower-case "may" is the verb far more often than the month.
        guard let month, month != "may", let m = monthNumber(month), let d = day.flatMap({ Int($0) }) else { return nil }
        let y: Int
        if let explicit, let n = Int(explicit) { y = explicit.utf16.count == 2 ? 2000 + n : n }
        else { y = m >= 8 ? yearStart : yearStart + 1 }
        return validKey(y, m, d)
    }

    private static func withRange(_ date: String?, _ endDate: String?) -> TitleDate? {
        guard let date else { return nil }
        guard let endDate else { return TitleDate(date: date) }
        // Backwards isn't a range at all: let the plain dates win.
        if endDate < date { return nil }
        // Over a fortnight is a span, not a session week: keep its start.
        if daysBetween(date, endDate) > 14 || endDate == date { return TitleDate(date: date) }
        return TitleDate(date: date, endDate: endDate)
    }

    private static func candidates(_ text: String, _ yearStart: Int) -> [Candidate] {
        var out: [Candidate] = []
        func collect(_ re: JSRegex, _ build: (JSRegex.Match) -> TitleDate?) {
            for m in re.all(text) {
                if let value = build(m) { out.append(Candidate(index: m.index, length: m.length, value: value)) }
            }
        }
        collect(crossMonthRange) { m in
            guard let m1 = m[2], let m2 = m[5], let start = monthNumber(m1), let end = monthNumber(m2) else { return nil }
            // A year written only at the end applies to the start too.
            var startYear = m[3]
            if startYear == nil, let y2 = m[6].flatMap({ Int($0) }) { startYear = String(start > end ? y2 - 1 : y2) }
            return withRange(dayMonth(m[1], m1, startYear, yearStart), dayMonth(m[4], m2, m[6], yearStart))
        }
        collect(sameMonthRange) { m in withRange(dayMonth(m[1], m[3], m[4], yearStart), dayMonth(m[2], m[3], m[4], yearStart)) }
        collect(dayMonthRe) { m in dayMonth(m[1], m[2], m[3], yearStart).map { TitleDate(date: $0) } }
        collect(monthDayRe) { m in
            guard let word = m[1], monthNumber(word) != nil, wholeMonth.test(word) else { return nil }
            return dayMonth(m[2], word, m[3], yearStart).map { TitleDate(date: $0) }
        }
        collect(numeric) { m in
            guard let d = m[1].flatMap({ Int($0) }), let mo = m[3].flatMap({ Int($0) }), let raw = m[4], let y = Int(raw) else { return nil }
            return validKey(raw.utf16.count == 2 ? 2000 + y : y, mo, d).map { TitleDate(date: $0) }
        }
        collect(iso) { m in
            guard let y = m[1].flatMap({ Int($0) }), let mo = m[2].flatMap({ Int($0) }), let d = m[3].flatMap({ Int($0) }) else { return nil }
            return validKey(y, mo, d).map { TitleDate(date: $0) }
        }
        return out
    }

    private static let time12 = JSRegex(#"(?<![0-9:.])(\d{1,2})(?:[:.](\d{2}))?\s*(am|pm)\b"#, "i")
    private static let timeNoon = JSRegex(#"\b(?:12\s*)?(?:noon|midday)\b"#, "i")
    // A one-digit hour needs a colon: "BLOCK 1.10" is a section number, not 01:10.
    private static let time24 = JSRegex(#"(?<![0-9.:/])(?:([01]\d|2[0-3])[:.]|(\d):)([0-5]\d)(?![0-9.:/])"#)

    private static func hhmm(_ h: Int, _ m: Int) -> String { String(format: "%02d:%02d", h, m) }

    private static func parseTime(_ text: String) -> String? {
        if let m = time12.exec(text), var h = m[1].flatMap({ Int($0) }) {
            let min = m[2].flatMap { Int($0) } ?? 0
            if h >= 1, h <= 12, min < 60 {
                let half = m[3]?.lowercased()
                if half == "pm", h != 12 { h += 12 }
                if half == "am", h == 12 { h = 0 }
                return hhmm(h, min)
            }
        }
        if timeNoon.test(text) { return "12:00" }
        if let m = time24.exec(text), let h = (m[1] ?? m[2]).flatMap({ Int($0) }), let min = m[3].flatMap({ Int($0) }) {
            return hhmm(h, min)
        }
        return nil
    }

    /// `parseTitleDate`, plus the matched span. A date whose preceding text matches `skipAfter`
    /// (anchored with `$`) is skipped, along with anything overlapping it.
    static func findTitleDate(_ text: String, yearStart: Int, skipping skipAfter: JSRegex?) -> TitleDateMatch? {
        if text.isEmpty { return nil }
        var found = candidates(text, yearStart)
        var skipped: [Candidate] = []
        if let skipAfter {
            skipped = found.filter { skipAfter.test(text.jsSlice(0, $0.index)) }
            found = found.filter { c in !skipped.contains { c.index < $0.index + $0.length && $0.index < c.index + c.length } }
        }
        // Earliest in the text; at the same position the longest (a range beats its first day).
        guard let best = found.stableSorted({ a, b in a.index != b.index ? a.index - b.index : b.length - a.length }).first
        else { return nil }
        // Look for a time with the dates blanked out, so "12.11.2026" can't read as 12:11.
        let blanked = NSMutableString(string: text)
        for s in [best] + skipped {
            blanked.replaceCharacters(in: NSRange(location: s.index, length: s.length), with: String(repeating: " ", count: s.length))
        }
        return TitleDateMatch(date: best.value.date, endDate: best.value.endDate, time: parseTime(blanked as String),
                              index: best.index, length: best.length)
    }

    /// `skipAfter` is a case-insensitive pattern.
    public static func findTitleDate(_ text: String, yearStart: Int, skipAfter: String? = nil) -> TitleDateMatch? {
        findTitleDate(text, yearStart: yearStart, skipping: skipAfter.map { JSRegex($0, "i") })
    }

    /// The first calendar date written in the text. A date with no year is placed in the academic
    /// year starting 1 August `yearStart`. Week, lecture and block numbers are never dates.
    public static func parseTitleDate(_ text: String, yearStart: Int, skipAfter: String? = nil) -> TitleDate? {
        findTitleDate(text, yearStart: yearStart, skipAfter: skipAfter).map { TitleDate(date: $0.date, endDate: $0.endDate, time: $0.time) }
    }

    // MARK: London wall clock

    /// A London wall time ("HH:mm") on a London day → UTC ISO instant. The offset is read at the
    /// target instant, in two passes, so clock-change Sundays come out right.
    public static func londonWallTimeToIso(_ key: String, _ time: String) -> String? {
        guard let m = JSRegex(#"^([01]\d|2[0-3]):([0-5]\d)$"#).exec(time), isDateKey(key), let noon = LondonDay.date(key, "12:00"),
              let h = m[1].flatMap({ Int($0) }), let min = m[2].flatMap({ Int($0) }) else { return nil }
        // UTC midnight of the day, from London noon (which is 11:00 or 12:00 UTC).
        let midnight = (noon.timeIntervalSince1970 / 86_400).rounded(.down) * 86_400
        let wall = midnight + Double(h * 3600 + min * 60)
        func offset(_ t: Double) -> Double { Double(LondonDay.zone.secondsFromGMT(for: Date(timeIntervalSince1970: t))) }
        let guess = wall - offset(midnight)
        return Instant.string(Date(timeIntervalSince1970: wall - offset(guess)))
    }

    /// The `due_at` to store once an item's London day becomes `dueOn`: none stays none; a time already
    /// on that day stays; otherwise the same London wall-clock time moved to the new day.
    public static func dueAtOnDay(_ previousDueAt: String?, _ dueOn: String) -> String? {
        guard let previousDueAt, !previousDueAt.isEmpty, let at = Instant.parse(previousDueAt) else { return nil }
        if LondonDay.key(at) == dueOn { return previousDueAt }
        return londonWallTimeToIso(dueOn, LondonDay.time(at))
    }
}
