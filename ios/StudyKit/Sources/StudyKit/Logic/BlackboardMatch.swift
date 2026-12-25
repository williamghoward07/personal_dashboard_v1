import Foundation

/// One embedded link on a Blackboard content item (`bb_content.links`).
public struct BbLink: Codable, Sendable, Hashable {
    public var href: String
    public var label: String
    /// talis | panopto | file | slides | other
    public var kind: String
    public var mime: String?
    public init(href: String, label: String, kind: String, mime: String? = nil) {
        self.href = href; self.label = label; self.kind = kind; self.mime = mime
    }

    /// `bb_content.links` as links; entries without an href or kind are dropped.
    public static func list(_ json: JSONValue) -> [BbLink] {
        (json.array ?? []).compactMap { l in
            guard case .string(let href) = l["href"], case .string(let kind) = l["kind"] else { return nil }
            var label = "", mime: String?
            if case .string(let v) = l["label"] { label = v }
            if case .string(let v) = l["mime"] { mime = v }
            return BbLink(href: href, label: label, kind: kind, mime: mime)
        }
    }
}

/// Lecture ↔ Blackboard matching (lib/blackboard/match.ts): which content items belong to one
/// timetable session. Never looks at or changes prep state.
///
/// A session is found by what Blackboard writes in its titles: a date, a lecture number or a week
/// label; failing a date there, by the day an embedded Panopto recording is named after, and last
/// by a term. Week labels come in two scales: Durham university weeks (week 12 = the first teaching
/// week) and teaching weeks; `BbCourse.weekOffset` turns a course's labels into university weeks.
public enum BlackboardMatch {
    public typealias TitleDate = WorkLogic.TitleDate

    // MARK: - University weeks

    /// University week 12 is the first teaching week.
    static let firstTeachingWeek = 12

    /// The Monday of university week 1: the Monday of the earliest module session, 11 weeks back.
    public static func defaultWeekOneStart(_ sessions: [TimetableSession]) -> String? {
        var earliest: String?
        for s in sessions where !(s.moduleCode ?? "").isEmpty {
            let day = dayOf(s.start)
            if earliest == nil || day < earliest! { earliest = day }
        }
        return earliest.map { WorkLogic.addDays(WorkLogic.mondayOf($0), -(firstTeachingWeek - 1) * 7) }
    }

    /// University week number of a London day (week 1 starts on `weekOneStart`).
    public static func universityWeekOf(_ dateKey: String, weekOneStart: String) -> Int {
        Int((Double(WorkLogic.daysBetween(weekOneStart, dateKey)) / 7).rounded(.down)) + 1
    }

    /// The academic year a university-week calendar serves (week 1 sits in late July).
    public static func yearStartForWeekOne(_ weekOneStart: String) -> Int {
        WorkLogic.academicYearStart(WorkLogic.addDays(weekOneStart, 28))
    }

    static func dayOf(_ instant: String) -> String { LondonDay.key(of: instant) ?? "" }

    // MARK: - Title reading

    /// A title's date is a deadline, not a session, when it says "due …" / "deadline".
    private static let deadlineRE = JSRegex(#"\b(?:due|deadlines?|submit|submission|hand[- ]?in)\b"#, "i")
    /// A date straight after one of these says when the file changed, not which session it's for.
    private static let changeDateRE = JSRegex(
        #"(?:\b(?:updated|revised|amended|posted|uploaded|added|released|as\s+of|version(?:\s*\d+(?:\.\d+)*)?)|\bv\d+(?:\.\d+)*)(?:\s*on)?[\s:\-–—]{0,4}(?:(?:mon|tue|wed|thu|fri|sat|sun)[a-z]*\.?,?\s*)?$"#, "i")

    private static func sessionDateMatch(_ title: String, _ yearStart: Int) -> WorkLogic.TitleDateMatch? {
        deadlineRE.test(title) ? nil : WorkLogic.findTitleDate(title, yearStart: yearStart, skipping: changeDateRE)
    }

    private static func sessionDateOf(_ title: String, _ yearStart: Int) -> TitleDate? {
        sessionDateMatch(title, yearStart).map { TitleDate(date: $0.date, endDate: $0.endDate) }
    }

    private static let weekRangeRE = JSRegex(#"\b(?:weeks?|wks?)\.?\s*(\d{1,2})\s*(?:-|–|—|to|&|and)\s*(?:weeks?\s*)?(\d{1,2})\b"#, "i")
    /// `parseWeekLabel` from lib/blackboard/normalise.ts.
    private static let weekRE = JSRegex(#"\b(?:weeks?|wks?)\.?\s*(\d{1,2})\b"#, "i")

    /// "Week 12" → 12...12; "Weeks 13-15" → 13...15. As labelled (not offset).
    private static func weekLabelOf(_ title: String) -> ClosedRange<Int>? {
        if let m = weekRangeRE.exec(title), let a = m[1].flatMap({ Int($0) }), let b = m[2].flatMap({ Int($0) }),
           b >= a, b - a <= 10 { return a...b }
        return weekRE.exec(title)?[1].flatMap { Int($0) }.map { $0...$0 }
    }

    /// Durham's three terms in university weeks; each takes in the vacation after it.
    private static let termWeeks = [firstTeachingWeek...23, 24...38, 39...52]
    private static let termRE = JSRegex(#"\bterm\s*(1|2|3|one|two|three|i{1,3})\b|\b(michaelmas|epiphany)\b|\b(easter)\s+term\b"#, "i")
    private static let termNumber = ["1": 1, "one": 1, "i": 1, "michaelmas": 1, "2": 2, "two": 2, "ii": 2, "epiphany": 2,
                                     "3": 3, "three": 3, "iii": 3, "easter": 3]

    private static func termWeeksOf(_ title: String) -> ClosedRange<Int>? {
        guard let m = termRE.exec(title), let word = m[1] ?? m[2] ?? m[3], let term = termNumber[word.lowercased()] else { return nil }
        return termWeeks[term - 1]
    }

    private static let sessionWordRE = JSRegex(
        #"\b(lectures?|tutorials?|seminars?|workshops?|practicals?|fieldwork|field\s?trips?|field\s?class(?:es)?|tests?)\b"#, "i")

    /// A timetable type that names no kind of session ("Online Session" → session).
    private static let genericSessionType = "session"

    private static let spaceRE = JSRegex(#"\s+"#)
    private static let onlineRE = JSRegex("^online ")
    private static let fieldworkRE = JSRegex("^field ?(?:work|trips?|class(?:es)?)$")
    private static let pluralRE = JSRegex("^(?:lecture|tutorial|seminar|workshop|practical|test)s$")

    /// Timetable or title session type → one comparable word ("Online Workshop" → workshop).
    public static func normaliseSessionType(_ type: String?) -> String? {
        guard let type, !type.isEmpty else { return nil }
        var t = spaceRE.replacingAll(type.jsTrimmed.lowercased(), with: " ")
        if t.isEmpty { return nil }
        t = onlineRE.replacingFirst(t, with: "")
        if fieldworkRE.test(t) { return "fieldwork" }
        if t == "exam" || t == "exams" { return "test" }
        if t == "lect" || t == "lec" { return "lecture" }
        if pluralRE.test(t) { return t.jsSlice(0, -1) }
        return t
    }

    /// The session types a title names: none, exactly one, or several (so it can't say).
    private enum NamedType: Equatable { case none, one(String), several }

    private static func sessionTypeOf(_ title: String) -> NamedType {
        let found = Set(sessionWordRE.all(title).compactMap { normaliseSessionType($0[1]) })
        if found.isEmpty { return .none }
        return found.count == 1 ? .one(found.first!) : .several
    }

    private static let numberWords = [
        "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10,
        "eleven": 11, "twelve": 12, "thirteen": 13, "fourteen": 14, "fifteen": 15, "sixteen": 16, "seventeen": 17,
        "eighteen": 18, "nineteen": 19, "twenty": 20,
    ]
    /// Singular session word + number. A plural ("Tutorials 1 & 2") counts several sessions, never one.
    /// Longer number words come first so "fourteen" isn't read as "four" (the `\b` would reject that anyway).
    private static let ordinalRE = JSRegex(
        #"\b(lecture|lect|lec|tutorial|seminar|workshop|practical)\s*\.?\s*(\d{1,2}|[ivx]{1,5}|"#
            + numberWords.keys.sorted { ($0.count, $1) > ($1.count, $0) }.joined(separator: "|")
            + #")\b(?![.\d])"#, "i")
    private static let shortLectureRE = JSRegex(#"\bL\s?(\d{1,2})\b(?![.\d])"#)
    /// One word straight before "Lecture 3" that names its series ("Climate Lecture 3", "FM Lecture 2").
    private static let seriesWordRE = JSRegex(#"(\p{L}{3,}|\p{Lu}{2})\s+$"#)
    /// "1. ", "2.3 ", "4) ", "(5) ", "a) " before a heading.
    private static let numberingPrefixRE = JSRegex(#"^\s*(?:\d+(?:\.\d+)*[.):]?|\(\d+\)|[a-z][.)])\s+"#, "i")
    private static let leadWordRE = JSRegex(#"[\p{L}\p{N}]+(?:['’\-–][\p{L}\p{N}]+)*"#)
    private static let bracketRE = JSRegex(#"[(\[{]"#)
    private static let maxHeadingQualifiers = 2

    /// True when the text before a session word leaves it opening the title.
    private static func opensTitle(_ lead: String) -> Bool {
        let rest = numberingPrefixRE.replacingFirst(lead, with: "")
        if bracketRE.test(rest) { return false }
        return leadWordRE.all(rest).count <= maxHeadingQualifiers
    }

    /// Words that never name a series ("Week 3 Lecture 2", "Online Lecture 2", "Slides Lecture 4").
    private static let notASeriesWord = Set(
        ("the and for with from into this that next last see week weeks block blocks unit units part session sessions " +
         "slides slide recording recordings recorded notes reading readings online live video panopto encore handout " +
         "handouts lecture lectures tutorial tutorials seminar seminars workshop workshops practical practicals pre post")
            .split(separator: " ").map(String.init))

    /// Upper case only: "Lecture in …" is not Lecture I.
    private static func romanValue(_ s: String) -> Int? {
        let values: [Character: Int] = ["I": 1, "V": 5, "X": 10]
        let digits = s.compactMap { values[$0] }
        guard !s.isEmpty, digits.count == s.count else { return nil }
        var total = 0
        for (i, v) in digits.enumerated() {
            total += v < (i + 1 < digits.count ? digits[i + 1] : 0) ? -v : v
        }
        return total > 0 && total <= 30 ? total : nil
    }

    private static func numberValue(_ s: String) -> Int? {
        Int(s) ?? numberWords[s.lowercased()] ?? romanValue(s)
    }

    /// The number of a unit heading: "Lecture 3", "L3", "Workshop I", "Tutorial Three", "FM Lecture 2".
    private static func ordinalOf(_ title: String) -> (ordinal: Int, type: String, series: String)? {
        for m in ordinalRE.all(title) {
            guard let n = m[2].flatMap(numberValue), n > 0, let type = normaliseSessionType(m[1]) else { continue }
            let lead = title.jsSlice(0, m.index)
            if !opensTitle(lead) { continue }
            var series = type
            if let word = seriesWordRE.exec(lead)?[1]?.lowercased(), !notASeriesWord.contains(word) { series = "\(word) \(type)" }
            return (n, type, series)
        }
        for short in shortLectureRE.all(title) {
            if let n = short[1].flatMap({ Int($0) }), n > 0, opensTitle(title.jsSlice(0, short.index)) {
                return (n, "lecture", "lecture")
            }
        }
        return nil
    }

    // MARK: - Coursework and admin pages

    /// A unit holding assessment, not teaching. (`[\W_]` as JavaScript reads it: ASCII.)
    private static let assessmentAreaRE = JSRegex(#"^[^A-Za-z0-9]*(?:assignments?|assessments?|formative|summative|coursework)\b"#, "i")
    /// Pages that are administrative by title wherever they sit.
    private static let adminTitleRE = JSRegex(
        #"\bdiscussion\s+boards?\b|\bQ\s*&\s*A\b|\bFAQs?\b|^[^A-Za-z0-9]*(?:general\s+)?help\b|\bstaff\b|\bcontacts?\b|\bwho\s+is\s+teaching\b"#, "i")

    private static func namesSession(_ title: String, _ yearStart: Int) -> Bool {
        sessionTypeOf(title) != .none || sessionDateMatch(title, yearStart) != nil
    }

    /// Coursework rather than session material. `up` is nearest first.
    private static func isCoursework(_ row: BbContent, up: [String], yearStart: Int) -> Bool {
        if row.kind == "assignment" || row.kind == "discussion" { return true }
        if deadlineRE.test(row.title) || assessmentAreaRE.test(row.title) { return true }
        if namesSession(row.title, yearStart) { return false }
        for title in up {
            if deadlineRE.test(title) || assessmentAreaRE.test(title) { return true }
            if namesSession(title, yearStart) { return false }
        }
        return false
    }

    // MARK: - Week calibration

    /// The most common value; a tie goes to the smaller absolute value, then the smaller value.
    private static func mode(_ values: [Int]) -> Int? {
        let counts = values.reduce(into: [Int: Int]()) { $0[$1, default: 0] += 1 }
        return counts.min { a, b in
            (-a.value, abs(a.key), a.key) < (-b.value, abs(b.key), b.key)
        }?.key
    }

    /// The offset that turns ONE course's week labels into university weeks.
    /// 1. Titles holding both a week and a session date: the most common difference.
    /// 2. Otherwise every label ≤ 11 → 11. 3. Every label ≥ 12, or none → 0.
    /// 4. Mixed: whichever of 0 and 11 lands more labelled items on a week the module meets; tie → 0.
    public static func calibrateWeekOffset(_ rows: [BbContent], weekOneStart: String, yearStart: Int,
                                           sessionDays: [String] = []) -> Int {
        var offsets: [Int] = []
        for row in rows {
            guard let week = weekLabelOf(row.title), let date = sessionDateOf(row.title, yearStart) else { continue }
            let offset = universityWeekOf(date.date, weekOneStart: weekOneStart) - week.lowerBound
            if offset >= 0 && offset < 52 { offsets.append(offset) }
        }
        if let fromDates = mode(offsets) { return fromDates }

        let labelled = rows.compactMap(\.weekLabel)
        if labelled.isEmpty { return 0 }
        let teachingOffset = firstTeachingWeek - 1
        if labelled.allSatisfy({ $0 <= teachingOffset }) { return teachingOffset }
        if labelled.allSatisfy({ $0 >= firstTeachingWeek }) { return 0 }

        let sessionWeeks = Set(sessionDays.map { universityWeekOf($0, weekOneStart: weekOneStart) })
        func score(_ offset: Int) -> Int { labelled.filter { sessionWeeks.contains($0 + offset) }.count }
        return score(teachingOffset) > score(0) ? teachingOffset : 0
    }

    /// A non-zero stored `week_offset` wins over calibration.
    public static func effectiveWeekOffset(_ course: BbCourse, _ rows: [BbContent], weekOneStart: String, yearStart: Int,
                                           sessionDays: [String] = []) -> Int {
        course.weekOffset != 0 ? course.weekOffset
            : calibrateWeekOffset(rows, weekOneStart: weekOneStart, yearStart: yearStart, sessionDays: sessionDays)
    }

    // MARK: - Content target

    public enum Via: String, Sendable, Hashable { case own, ancestor, ai }

    public struct ContentTarget: Sendable, Hashable {
        public var date, endDate: String?
        /// University week (label + offset), and the last one of a "Weeks 13-15" range.
        public var uniWeek, uniWeekEnd: Int?
        public var sessionType: String?
        public var ordinal: Int?
        /// The session type the ordinal counts.
        public var ordinalType: String?
        /// The numbered series a title ordinal belongs to; nil for an AI ordinal.
        public var ordinalSeries: String?
        /// Where the strongest signal (date, else week, else ordinal) came from.
        public var via: Via?
        public init(date: String? = nil, endDate: String? = nil, uniWeek: Int? = nil, uniWeekEnd: Int? = nil,
                    sessionType: String? = nil, ordinal: Int? = nil, ordinalType: String? = nil,
                    ordinalSeries: String? = nil, via: Via? = nil) {
            self.date = date; self.endDate = endDate; self.uniWeek = uniWeek; self.uniWeekEnd = uniWeekEnd
            self.sessionType = sessionType; self.ordinal = ordinal; self.ordinalType = ordinalType
            self.ordinalSeries = ordinalSeries; self.via = via
        }
    }

    /// An ancestor, outermost first. `childDate` is the date its children agree on.
    public struct TargetAncestor: Sendable, Hashable {
        public var title: String
        public var ai: BbContentAi?
        public var childDate: TitleDate?
        public init(title: String, ai: BbContentAi? = nil, childDate: TitleDate? = nil) {
            self.title = title; self.ai = ai; self.childDate = childDate
        }
    }

    /// Nearest first. Path titles fill in ancestors missing from the data.
    private static func nearestFirst(_ path: [String], _ ancestors: [TargetAncestor]) -> [TargetAncestor] {
        let missing = ancestors.count >= path.count ? [] : path.prefix(path.count - ancestors.count).map { TargetAncestor(title: $0) }
        return (missing + ancestors).reversed()
    }

    /// Own title date → own child date → the nearest ancestor's. No AI.
    private static func titleDateOf(_ title: String, _ childDate: TitleDate?, _ up: [TargetAncestor],
                                    _ yearStart: Int) -> (date: TitleDate, via: Via)? {
        if let own = sessionDateOf(title, yearStart) ?? childDate { return (own, .own) }
        for a in up {
            if let date = sessionDateOf(a.title, yearStart) ?? a.childDate { return (date, .ancestor) }
        }
        return nil
    }

    /// Where one content item points. Trust: a date in its own title (or `childDate`) → the nearest
    /// ancestor's → AI `explicit_date` → a week label, else AI `uni_week` → an ordinal from a title,
    /// else AI `lecture_ordinal` → the term a title names for this session type.
    public static func resolveContentTarget(title: String, path: [String], weekLabel: Int?, childDate: TitleDate? = nil,
                                            ancestors: [TargetAncestor] = [], ai: BbContentAi? = nil,
                                            yearStart: Int, weekOffset: Int) -> ContentTarget {
        let up = nearestFirst(path, ancestors)
        let ais = ([ai] + up.map(\.ai)).compactMap { $0 }
        var target = ContentTarget()

        // Date.
        let fromTitles = titleDateOf(title, childDate, up, yearStart)
        var date = fromTitles?.date
        var dateVia = fromTitles?.via
        if date == nil, let explicit = ais.lazy.compactMap(\.explicitDate).first(where: { !$0.isEmpty }) {
            date = TitleDate(date: explicit)
            dateVia = .ai
        }
        target.date = date?.date
        target.endDate = date?.endDate

        // Week.
        var week = weekLabelOf(title)
        var weekVia: Via? = week == nil ? nil : .own
        for a in up where week == nil {
            week = weekLabelOf(a.title)
            if week != nil { weekVia = .ancestor }
        }
        if week == nil, let w = weekLabel { week = w...w; weekVia = .ancestor }
        if week == nil, let w = ais.lazy.compactMap(\.uniWeek).first { week = w...w; weekVia = .ai }
        if let week {
            target.uniWeek = week.lowerBound + weekOffset
            if week.upperBound != week.lowerBound { target.uniWeekEnd = week.upperBound + weekOffset }
        }

        // Session type.
        let titles = [title] + up.map(\.title)
        var severalTypes = false
        for t in titles {
            let named = sessionTypeOf(t)
            if named == .none { continue }
            if case .one(let type) = named { target.sessionType = type } else { severalTypes = true }
            break
        }
        if target.sessionType == nil && !severalTypes {
            target.sessionType = normaliseSessionType(ais.first { !($0.sessionType ?? "").isEmpty }?.sessionType)
        }

        // Ordinal.
        var ordinal: (ordinal: Int, type: String, series: String?)?
        var ordinalVia: Via?
        for (i, t) in titles.enumerated() {
            if let o = ordinalOf(t) {
                ordinal = (o.ordinal, o.type, o.series)
                ordinalVia = i == 0 ? .own : .ancestor
                break
            }
        }
        if ordinal == nil, let a = ais.first(where: { ($0.lectureOrdinal ?? 0) > 0 }), let n = a.lectureOrdinal {
            ordinal = (n, normaliseSessionType(a.sessionType) ?? target.sessionType ?? "lecture", nil)
            ordinalVia = .ai
        }
        if let ordinal {
            target.ordinal = ordinal.ordinal
            target.ordinalType = ordinal.type
            target.ordinalSeries = ordinal.series
            if target.sessionType == nil { target.sessionType = ordinal.type }
        }

        target.via = date != nil ? dateVia : week != nil ? weekVia : ordinal != nil ? ordinalVia : nil

        // Term: only with nothing narrower, and only from a title that names this session type with it.
        if date == nil, week == nil, ordinal == nil, let type = target.sessionType,
           let i = titles.firstIndex(where: { sessionTypeOf($0) == .one(type) && termWeeksOf($0) != nil }),
           let term = termWeeksOf(titles[i]) {
            target.uniWeek = term.lowerBound
            target.uniWeekEnd = term.upperBound
            target.via = i == 0 ? .own : .ancestor
        }
        return target
    }

    // MARK: - Ordinals

    private static func byStart(_ a: TimetableSession, _ b: TimetableSession) -> Int {
        a.start != b.start ? compare(a.start, b.start) : compare(a.uid, b.uid)
    }

    /// Per module and per session type, each session's 1-based position in date order. Keyed by uid.
    public static func sessionOrdinals(_ sessions: [TimetableSession]) -> [String: Int] {
        var counts: [String: Int] = [:], ordinals: [String: Int] = [:]
        for s in sessions.stableSorted(byStart) {
            guard let code = s.moduleCode, !code.isEmpty else { continue }
            let key = "\(code)|\(normaliseSessionType(s.type) ?? "")"
            counts[key, default: 0] += 1
            ordinals[s.uid] = counts[key]
        }
        return ordinals
    }

    // MARK: - Course index

    /// How a numbered series' numbers map onto the module's sessions: position = number + offset.
    public struct SeriesOffset: Sendable, Hashable {
        public enum Source: String, Sendable, Hashable { case attached, dated, cumulative, `default` }
        public var offset: Int
        public var source: Source
        public init(offset: Int, source: Source) { self.offset = offset; self.source = source }
    }

    public enum Pin: String, Sendable, Hashable { case date, ordinal }

    public struct CourseIndexRow: Sendable, Hashable {
        public var content: BbContent
        public var ai: BbContentAi?
        /// Display role: slides, reading, recording, handout, task, admin, other.
        public var role: String
        /// Matched automatically at all: not administrative by title, not a container listed through its children.
        public var auto: Bool
        public var target: ContentTarget
        /// The session position the ordinal points at (number + series offset).
        public var position: Int?
        /// The position comes from a cumulative series (no direct evidence).
        public var inferred: Bool
        /// University weeks of a date that is no session day of the module.
        public var dateWeek: ClosedRange<Int>?
        public var coursework: Bool
        /// The date the row matches by: the target's, or for coursework a title date only.
        public var date: TitleDate?
        /// The row resolves to particular sessions, so it never matches by week. Nil without a timetable.
        public var pinned: Pin?
        public var byWeek: Bool
        public init(content: BbContent, ai: BbContentAi? = nil, role: String, auto: Bool, target: ContentTarget,
                    position: Int? = nil, inferred: Bool = false, dateWeek: ClosedRange<Int>? = nil, coursework: Bool = false,
                    date: TitleDate? = nil, pinned: Pin? = nil, byWeek: Bool = false) {
            self.content = content; self.ai = ai; self.role = role; self.auto = auto; self.target = target
            self.position = position; self.inferred = inferred; self.dateWeek = dateWeek; self.coursework = coursework
            self.date = date; self.pinned = pinned; self.byWeek = byWeek
        }
    }

    public struct ReadingList: Sendable, Hashable {
        public var href, label: String
        public init(href: String, label: String) { self.href = href; self.label = label }
    }

    /// Everything about a course that doesn't depend on which session is open.
    public struct CourseIndex: Sendable, Hashable {
        public var courseId: String
        public var weekOneStart: String
        public var yearStart, weekOffset: Int
        /// Live rows, in input order.
        public var rows: [CourseIndexRow]
        /// Session uid → position among the module's sessions of its type.
        public var ordinals: [String: Int]
        /// "type|series" ("lecture|climate lecture") → offset.
        public var series: [String: SeriesOffset]
        public var moduleReadingList: ReadingList?
        public init(courseId: String, weekOneStart: String, yearStart: Int, weekOffset: Int, rows: [CourseIndexRow],
                    ordinals: [String: Int], series: [String: SeriesOffset], moduleReadingList: ReadingList?) {
            self.courseId = courseId; self.weekOneStart = weekOneStart; self.yearStart = yearStart
            self.weekOffset = weekOffset; self.rows = rows; self.ordinals = ordinals; self.series = series
            self.moduleReadingList = moduleReadingList
        }
    }

    private static let chunkRE = JSRegex(#"[0-9]+|[^0-9]+"#)

    /// Numeric-aware, case-insensitive, locale-free: "Block 2" < "Block 10".
    private static func naturalCompare(_ a: String, _ b: String) -> Int {
        func chunks(_ s: String) -> [String] { chunkRE.all(s.lowercased()).compactMap { $0[0] } }
        let ax = chunks(a), bx = chunks(b)
        for (x, y) in zip(ax, bx) where x != y {
            if let c = x.first, c.isASCII, c.isNumber, let d = y.first, d.isASCII, d.isNumber {
                let n = (Double(x) ?? 0) - (Double(y) ?? 0)
                return n != 0 ? (n < 0 ? -1 : 1) : x.utf16.count - y.utf16.count
            }
            return x.utf16.lexicographicallyPrecedes(y.utf16) ? -1 : 1
        }
        return ax.count - bx.count
    }

    private static func comparePaths(_ a: [String], _ b: [String]) -> Int {
        for (x, y) in zip(a, b) {
            let c = naturalCompare(x, y)
            if c != 0 { return c }
        }
        return a.count - b.count
    }

    /// Words a recording title may carry next to its date and still be "just a date".
    private static let dateTitleWords = Set(
        ("recording recordings recorded lecture lectures lec panopto encore video capture session class live online part pt " +
         "the and of in at am pm seminar tutorial workshop practical monday tuesday wednesday thursday friday saturday sunday " +
         "mon tue tues wed thu thur thurs fri sat sun").split(separator: " ").map(String.init))

    private static let wordsRE = JSRegex(#"[\p{L}\p{N}]+"#)
    private static func words(_ text: String) -> [String] { wordsRE.all(text.lowercased()).compactMap { $0[0] } }

    private static let clockRE = JSRegex(#"\b\d{1,2}(?:[:.]\d{2})?\s*(?:am|pm)\b"#, "i")
    private static let timeRE = JSRegex(#"\b\d{1,2}[:.]\d{2}\b"#)
    private static let shortNumberRE = JSRegex(#"^\d{1,2}$"#)

    /// The date of a title that is essentially just a date: "13/10/2026 : Human Geography".
    private static func justDateOf(_ title: String, _ yearStart: Int, _ nameWords: Set<String>) -> TitleDate? {
        guard let m = sessionDateMatch(title, yearStart) else { return nil }
        let outside = title.jsSlice(0, m.index) + " " + title.jsSlice(m.index + m.length)
        let rest = timeRE.replacingAll(clockRE.replacingAll(outside, with: " "), with: " ")
        let ok = words(rest).allSatisfy { dateTitleWords.contains($0) || nameWords.contains($0) || shortNumberRE.test($0) }
        return ok ? TitleDate(date: m.date, endDate: m.endDate) : nil
    }

    /// The date a Panopto link is named after; the label must open with it.
    private static func recordingDateOf(_ link: BbLink, _ yearStart: Int) -> TitleDate? {
        guard link.kind == "panopto", !link.label.isEmpty, let m = sessionDateMatch(link.label, yearStart),
              m.endDate == nil, link.label.jsSlice(0, m.index).jsTrimmed.isEmpty else { return nil }
        return TitleDate(date: m.date)
    }

    private struct IndexedSession {
        let uid, day: String
        let week: Int
    }

    private static func onDays(_ list: [IndexedSession], _ date: TitleDate) -> [IndexedSession] {
        let end = date.endDate ?? date.date
        return list.filter { $0.day >= date.date && $0.day <= end }
    }

    private struct SeriesInfo {
        let key, type: String
        /// Highest number seen: the slots the series takes up.
        var max = 0
        /// The first parent path of its members: where it sits in the course.
        var path: [String]
        var dated: [Int] = [], attached: [Int] = []
    }

    private struct Entry {
        let row: BbContent
        let links: [BbLink]
        let ai: BbContentAi?
        let ancestors: [TargetAncestor]
        let childDate: TitleDate?
        let up: [TargetAncestor]
        let target: ContentTarget
        let coursework: Bool
    }

    /// Per-course precomputation for `matchSession`. Pure and deterministic.
    /// - A folder or lesson with no date takes the one its "just a date" children agree on.
    /// - An item with no date takes the day its Panopto links are named after, when they agree.
    /// - Numbered series: dated or hand-attached members give offset = session position − number.
    /// - Several series of one type with no evidence are counted on from each other in course order.
    ///
    /// `sessions` is this module's timetable, every type; without it series calibration and the
    /// week-of-a-date fallback are off.
    public static func buildCourseIndex(
        course: BbCourse, contents allContents: [BbContent], ai aiRows: [BbContentAi] = [],
        overrides: [BbSessionOverride] = [], weekOneStart: String, sessions: [TimetableSession] = [],
        yearStart yearGiven: Int? = nil, weekOffset offsetGiven: Int? = nil
    ) -> CourseIndex {
        let yearStart = yearGiven ?? yearStartForWeekOne(weekOneStart)
        let contents = allContents.filter { $0.removedAt == nil && $0.courseId == course.id }
        let weekOffset = offsetGiven ?? effectiveWeekOffset(
            course, contents, weekOneStart: weekOneStart, yearStart: yearStart, sessionDays: sessions.map { dayOf($0.start) })
        let aiById = Dictionary(aiRows.map { ($0.contentId, $0) }, uniquingKeysWith: { $1 })

        // Sessions per normalised type in date order (as sessionOrdinals counts them).
        var byType: [String: [IndexedSession]] = [:]
        var typeOfUid: [String: String] = [:]
        var ordinals: [String: Int] = [:]
        var allSessions: [IndexedSession] = []
        for s in sessions.stableSorted(byStart) {
            let type = normaliseSessionType(s.type) ?? ""
            let day = dayOf(s.start)
            let entry = IndexedSession(uid: s.uid, day: day, week: universityWeekOf(day, weekOneStart: weekOneStart))
            byType[type, default: []].append(entry)
            typeOfUid[s.uid] = type
            ordinals[s.uid] = byType[type]!.count
            allSessions.append(entry)
        }

        let byBbId = Dictionary(contents.map { ($0.bbId, $0) }, uniquingKeysWith: { $1 })
        var children: [String: [BbContent]] = [:]
        for c in contents {
            if let parent = c.parentBbId, !parent.isEmpty { children[parent, default: []].append(c) }
        }

        // Dates from dated children.
        var nameWords = Set(words(course.name))
        for s in sessions { nameWords.formUnion(words(s.moduleName) + words(s.moduleCode ?? "")) }
        var childDate: [String: TitleDate] = [:]
        for c in contents {
            if (c.kind != "folder" && c.kind != "lesson") || sessionDateOf(c.title, yearStart) != nil { continue }
            let dates = (children[c.bbId] ?? []).compactMap { justDateOf($0.title, yearStart, nameWords) }
            if let first = dates.first, dates.allSatisfy({ $0.date == first.date && $0.endDate == first.endDate }) {
                childDate[c.id] = first
            }
        }

        // Dates from embedded recordings.
        func recordingDate(_ links: [BbLink]) -> TitleDate? {
            let dates = links.compactMap { recordingDateOf($0, yearStart) }
                .filter { allSessions.isEmpty || !onDays(allSessions, $0).isEmpty }
            guard let first = dates.first, dates.allSatisfy({ $0.date == first.date }) else { return nil }
            return first
        }

        func ancestorsOf(_ row: BbContent) -> [TargetAncestor] {
            var chain: [TargetAncestor] = []
            var seen: Set<String> = [row.bbId]
            var parentId = row.parentBbId
            while let id = parentId, !id.isEmpty, !seen.contains(id) {
                seen.insert(id)
                guard let parent = byBbId[id] else { break }
                chain.insert(TargetAncestor(title: parent.title, ai: aiById[parent.id], childDate: childDate[parent.id]), at: 0)
                parentId = parent.parentBbId
            }
            return chain
        }

        let entries = contents.map { row in
            let ancestors = ancestorsOf(row)
            let ai = aiById[row.id]
            let links = BbLink.list(row.links)
            let up = nearestFirst(row.path, ancestors)
            let coursework = isCoursework(row, up: up.map(\.title), yearStart: yearStart)
            let ownDate = childDate[row.id] ?? (coursework ? nil : recordingDate(links))
            let target = resolveContentTarget(title: row.title, path: row.path, weekLabel: row.weekLabel, childDate: ownDate,
                                              ancestors: ancestors, ai: ai, yearStart: yearStart, weekOffset: weekOffset)
            return Entry(row: row, links: links, ai: ai, ancestors: ancestors, childDate: ownDate, up: up,
                         target: target, coursework: coursework)
        }

        // Numbered series and the evidence for their offsets (coursework never counts).
        func seriesKey(_ type: String, _ name: String) -> String { "\(type)|\(name)" }
        var series: [String: SeriesInfo] = [:]
        for e in entries where !e.coursework {
            guard let own = ordinalOf(e.row.title) else { continue }
            let key = seriesKey(own.type, own.series)
            var info = series[key] ?? SeriesInfo(key: key, type: own.type, path: e.row.path)
            info.max = Swift.max(info.max, own.ordinal)
            if comparePaths(e.row.path, info.path) < 0 { info.path = e.row.path }
            if let date = titleDateOf(e.row.title, e.childDate, e.up, yearStart) {
                let on = onDays(byType[own.type] ?? [], date.date)
                if on.count == 1 { info.dated.append((ordinals[on[0].uid] ?? 0) - own.ordinal) }
            }
            series[key] = info
        }
        let entryById = Dictionary(entries.map { ($0.row.id, $0) }, uniquingKeysWith: { $1 })
        for o in overrides where o.action == "attach" {
            guard let t = entryById[o.contentId]?.target, let name = t.ordinalSeries, let n = t.ordinal,
                  let type = t.ordinalType, let position = ordinals[o.sessionUid], typeOfUid[o.sessionUid] == type else { continue }
            series[seriesKey(type, name)]?.attached.append(position - n)
        }

        var offsets: [String: SeriesOffset] = [:]
        for (key, info) in series {
            if let attached = mode(info.attached) { offsets[key] = SeriesOffset(offset: attached, source: .attached) }
            else if let dated = mode(info.dated) { offsets[key] = SeriesOffset(offset: dated, source: .dated) }
        }

        // Several series of one type with no evidence: count on, in course order.
        for type in Set(series.values.map(\.type)) {
            let list = series.values.filter { $0.type == type }.stableSorted { a, b in
                let c = comparePaths(a.path, b.path)
                return c != 0 ? c : compare(a.key, b.key)
            }
            let timetable = byType[type] ?? []
            if list.count < 2 || timetable.isEmpty || list.allSatisfy({ offsets[$0.key] != nil }) { continue }

            // Sessions stand-alone units of this type claim by their own date or week.
            var claimed: Set<Int> = []
            for e in entries {
                if e.coursework || e.target.ordinal != nil || sessionTypeOf(e.row.title) != .one(type) { continue }
                var hit: IndexedSession?
                if let date = sessionDateOf(e.row.title, yearStart) {
                    let dayWeek = universityWeekOf(date.date, weekOneStart: weekOneStart)
                    hit = onDays(timetable, date).first ?? timetable.first { $0.week == dayWeek }
                } else if let week = weekLabelOf(e.row.title) {
                    hit = timetable.first { $0.week >= week.lowerBound + weekOffset && $0.week <= week.upperBound + weekOffset }
                }
                if let hit { claimed.insert(ordinals[hit.uid] ?? 0) }
            }

            var cursor = 0
            for info in list {
                if let known = offsets[info.key] {
                    cursor = Swift.max(cursor, known.offset + info.max)
                    continue
                }
                while claimed.contains(cursor + 1) { cursor += 1 }
                offsets[info.key] = SeriesOffset(offset: cursor, source: .cumulative)
                cursor += info.max
            }
        }
        for key in series.keys where offsets[key] == nil { offsets[key] = SeriesOffset(offset: 0, source: .default) }

        let rows = entries.map { e in
            let target = e.target
            let container = e.row.kind == "folder" || e.row.kind == "lesson"
            let hasChildren = children[e.row.bbId] != nil
            // A unit with children is listed through them; an empty one stands for itself.
            let auto = !adminTitleRE.test(displayTitle(title: e.row.title, path: e.row.path)) && !(container && hasChildren)
            let emptyUnit = container && !hasChildren && e.links.isEmpty
            var position = target.ordinal
            var inferred = false
            if let n = target.ordinal, let name = target.ordinalSeries, let type = target.ordinalType,
               let s = offsets[seriesKey(type, name)] {
                position = n + s.offset
                inferred = s.source == .cumulative
            }
            if e.coursework { position = nil }

            var date: TitleDate?
            if e.coursework { date = titleDateOf(e.row.title, e.childDate, e.up, yearStart)?.date }
            else if let d = target.date { date = TitleDate(date: d, endDate: target.endDate) }

            var indexed = CourseIndexRow(content: e.row, ai: e.ai, role: emptyUnit ? "other" : resolveRole(e.links, e.ai),
                                         auto: auto, target: target, position: position, inferred: inferred,
                                         coursework: e.coursework, date: date)

            // Sessions an item of this type can be dated to (a generic "Session" takes any type).
            let relevant = target.sessionType.map { wanted in
                allSessions.filter { let t = typeOfUid[$0.uid] ?? ""; return t == wanted || t == genericSessionType }
            } ?? allSessions
            if !allSessions.isEmpty {
                let ofOrdinalType = target.ordinalType.flatMap { byType[$0] } ?? []
                if let date, !onDays(relevant, date).isEmpty {
                    indexed.pinned = .date
                } else if let position, typeCompatible(target.sessionType, target.ordinalType),
                          position >= 1, position <= ofOrdinalType.count {
                    indexed.pinned = .ordinal
                }
            }
            // Without a timetable a date or number can't be checked: it never spreads by week.
            let unresolved = !allSessions.isEmpty ? indexed.pinned == nil : date == nil && position == nil
            indexed.byWeek = unresolved && !e.coursework && e.ai?.role != "admin"

            if !e.coursework, let d = target.date, target.uniWeek == nil, !allSessions.isEmpty,
               onDays(relevant, TitleDate(date: d, endDate: target.endDate)).isEmpty {
                let a = universityWeekOf(d, weekOneStart: weekOneStart)
                let b = universityWeekOf(target.endDate ?? d, weekOneStart: weekOneStart)
                if a <= b { indexed.dateWeek = a...b }
            }
            return indexed
        }

        return CourseIndex(courseId: course.id, weekOneStart: weekOneStart, yearStart: yearStart, weekOffset: weekOffset,
                           rows: rows, ordinals: ordinals, series: offsets, moduleReadingList: moduleReadingList(contents))
    }

    // MARK: - Matching

    public enum Confidence: String, Sendable, Hashable, CaseIterable { case attached, date, ordinal, week }

    public struct MatchedContent: Sendable, Hashable, Identifiable {
        public var content: BbContent
        public var role: String
        public var href: String?
        public var label: String
        public var confidence: Confidence
        /// An 'ordinal' match counted on from earlier series: show it as a best guess.
        public var inferred: Bool
        public var id: String { content.id }
        public init(content: BbContent, role: String, href: String?, label: String, confidence: Confidence, inferred: Bool = false) {
            self.content = content; self.role = role; self.href = href; self.label = label
            self.confidence = confidence; self.inferred = inferred
        }
    }

    public struct SessionMatch: Sendable, Hashable {
        public var slides, readings, recordings, other: [MatchedContent]
        /// Would have matched but carry a `hide` override; in no other group.
        public var hidden: [MatchedContent]
        /// Non-dismissed key dates for this session (its day, or its week/type).
        public var keyDates: [BbKeyDate]
        public var moduleReadingList: ReadingList?
        public var uniWeek, weekOffset: Int
        public init(slides: [MatchedContent], readings: [MatchedContent], recordings: [MatchedContent], other: [MatchedContent],
                    hidden: [MatchedContent], keyDates: [BbKeyDate], moduleReadingList: ReadingList?, uniWeek: Int, weekOffset: Int) {
            self.slides = slides; self.readings = readings; self.recordings = recordings; self.other = other
            self.hidden = hidden; self.keyDates = keyDates; self.moduleReadingList = moduleReadingList
            self.uniWeek = uniWeek; self.weekOffset = weekOffset
        }
    }

    public struct MatchContext: Sendable {
        public var course: BbCourse
        /// This course's content rows. Removed rows are ignored.
        public var contents: [BbContent]
        public var ai: [BbContentAi]
        /// hide/attach apply to their session's uid only.
        public var overrides: [BbSessionOverride]
        public var keyDates: [BbKeyDate]
        public var weekOneStart: String
        /// This session's ordinal among its module's sessions of its type (`sessionOrdinals`).
        public var ordinal: Int?
        /// Precomputed effective offset; calibrated from `contents` when nil.
        public var weekOffset: Int?
        /// This module's timetable sessions.
        public var sessions: [TimetableSession]
        /// `buildCourseIndex` for this course, built once per module load. Rebuilt when it doesn't fit.
        public var index: CourseIndex?
        public init(course: BbCourse, contents: [BbContent], ai: [BbContentAi] = [], overrides: [BbSessionOverride] = [],
                    keyDates: [BbKeyDate] = [], weekOneStart: String, ordinal: Int? = nil, weekOffset: Int? = nil,
                    sessions: [TimetableSession] = [], index: CourseIndex? = nil) {
            self.course = course; self.contents = contents; self.ai = ai; self.overrides = overrides
            self.keyDates = keyDates; self.weekOneStart = weekOneStart; self.ordinal = ordinal
            self.weekOffset = weekOffset; self.sessions = sessions; self.index = index
        }
    }

    private static func typeCompatible(_ itemType: String?, _ sessionType: String?) -> Bool {
        guard let t = normaliseSessionType(itemType), let sessionType else { return true }
        return t == sessionType
    }

    private static func resolveRole(_ links: [BbLink], _ ai: BbContentAi?) -> String {
        func has(_ kind: String) -> Bool { links.contains { $0.kind == kind } }
        if has("slides") { return "slides" }
        if has("talis") || ai?.role == "reading" { return "reading" }
        if has("panopto") || ai?.role == "recording" { return "recording" }
        return ai?.role ?? "other"
    }

    private static let roleLink = ["slides": "slides", "reading": "talis", "recording": "panopto"]
    private static let relevantLinks: Set<String> = ["slides", "talis", "panopto", "file"]
    private static let ultraBodyRE = JSRegex("^ultraDocumentBody$", "i")

    /// What to call a content row: an Ultra "ultraDocumentBody" child shows its parent's title.
    public static func displayTitle(title: String, path: [String]) -> String {
        if let parent = path.last, !parent.isEmpty, ultraBodyRE.test(title.jsTrimmed) { return parent }
        return title
    }

    private static func label(_ link: BbLink, _ row: BbContent) -> String {
        let label = link.label.jsTrimmed
        return label.isEmpty ? displayTitle(title: row.title, path: row.path) : label
    }

    private static func linkFor(_ row: BbContent, _ role: String) -> (href: String?, label: String) {
        let links = BbLink.list(row.links)
        if let link = roleLink[role].flatMap({ kind in links.first { $0.kind == kind } })
            ?? links.first(where: { relevantLinks.contains($0.kind) }) {
            return (link.href, label(link, row))
        }
        return (row.url, displayTitle(title: row.title, path: row.path))
    }

    private static func covers(_ date: TitleDate?, _ day: String) -> Bool {
        guard let date else { return false }
        return date.date <= day && day <= (date.endDate ?? date.date)
    }

    private static func coversWeek(_ target: ContentTarget, _ week: Int) -> Bool {
        guard let first = target.uniWeek else { return false }
        return first <= week && week <= (target.uniWeekEnd ?? first)
    }

    /// The strongest way a row matches the session: date → ordinal → week (only rows `byWeek`).
    private static func confidence(_ row: CourseIndexRow, day: String, week: Int, type: String?, ordinal: Int?) -> Confidence? {
        let dated = covers(row.date, day)
        // A generic "Session" says nothing about its kind: an item dated to its day fits whatever its type.
        if dated && type == genericSessionType { return .date }
        if !typeCompatible(row.target.sessionType, type) { return nil }
        if dated { return .date }
        if row.pinned != .date, let position = row.position, position == ordinal, row.target.ordinalType == type {
            return .ordinal
        }
        if !row.byWeek { return nil }
        if coversWeek(row.target, week) || row.dateWeek?.contains(week) == true { return .week }
        return nil
    }

    /// What Blackboard holds for one session: slides, readings, recordings, other items, key dates
    /// and the module reading list. `hide` overrides move an item to `hidden`; `attach` adds one.
    public static func matchSession(_ session: some TimetabledSession, _ ctx: MatchContext) -> SessionMatch {
        let day = dayOf(session.start)
        let yearStart = WorkLogic.academicYearStart(day)
        let index: CourseIndex
        if let i = ctx.index, i.courseId == ctx.course.id, i.weekOneStart == ctx.weekOneStart, i.yearStart == yearStart,
           ctx.weekOffset == nil || ctx.weekOffset == i.weekOffset {
            index = i
        } else {
            index = buildCourseIndex(course: ctx.course, contents: ctx.contents, ai: ctx.ai, overrides: ctx.overrides,
                                     weekOneStart: ctx.weekOneStart, sessions: ctx.sessions, yearStart: yearStart,
                                     weekOffset: ctx.weekOffset)
        }
        let weekOffset = index.weekOffset
        let week = universityWeekOf(day, weekOneStart: ctx.weekOneStart)
        let type = normaliseSessionType(session.type)
        let ordinal = ctx.ordinal ?? index.ordinals[session.uid]

        var hidden: Set<String> = [], attached: Set<String> = []
        for o in ctx.overrides where o.sessionUid == session.uid {
            if o.action == "hide" { hidden.insert(o.contentId) }
            else if o.action == "attach" { attached.insert(o.contentId) }
        }

        var matched: [MatchedContent] = [], hiddenMatched: [MatchedContent] = []
        for row in index.rows {
            let content = row.content
            var found: Confidence?
            if attached.contains(content.id) { found = .attached }
            else if row.auto { found = confidence(row, day: day, week: week, type: type, ordinal: ordinal) }
            guard let found else { continue }
            let link = linkFor(content, row.role)
            let m = MatchedContent(content: content, role: row.role, href: link.href, label: link.label, confidence: found,
                                   inferred: found == .ordinal && row.inferred)
            if hidden.contains(content.id) { hiddenMatched.append(m) } else { matched.append(m) }
        }
        let rank = Confidence.allCases
        func byRank(_ a: MatchedContent, _ b: MatchedContent) -> Int {
            rank.firstIndex(of: a.confidence)! - rank.firstIndex(of: b.confidence)!
        }
        matched = matched.stableSorted(byRank)

        let keyDates = ctx.keyDates
            .filter { $0.courseId == ctx.course.id && $0.status != "dismissed" }
            .filter { typeCompatible($0.forSessionType, type) }
            .filter { kd in kd.dueOn == day || kd.forWeek.map { $0 + weekOffset == week } == true }
            .stableSorted { a, b in a.dueOn != b.dueOn ? compare(a.dueOn, b.dueOn) : compareText(a.title, b.title) }

        return SessionMatch(
            slides: matched.filter { $0.role == "slides" },
            readings: matched.filter { $0.role == "reading" },
            recordings: matched.filter { $0.role == "recording" },
            other: matched.filter { !["slides", "reading", "recording"].contains($0.role) },
            hidden: hiddenMatched.stableSorted(byRank), keyDates: keyDates,
            moduleReadingList: index.moduleReadingList, uniWeek: week, weekOffset: weekOffset)
    }

    /// The course's top-level item with a Talis link.
    public static func moduleReadingList(_ contents: [BbContent]) -> ReadingList? {
        for row in contents {
            if row.removedAt != nil || !(row.parentBbId ?? "").isEmpty || !row.path.isEmpty { continue }
            if let link = BbLink.list(row.links).first(where: { $0.kind == "talis" }) {
                return ReadingList(href: link.href, label: label(link, row))
            }
        }
        return nil
    }

    // MARK: - One session from table rows (lib/blackboard/use-session-blackboard.ts)

    public struct SessionBlackboard: Sendable, Hashable {
        /// Nil when the session's module has no Blackboard course, or week 1 can't be worked out.
        public var match: SessionMatch?
        public var course: BbCourse?
        public var error: String?
        public init(match: SessionMatch? = nil, course: BbCourse? = nil, error: String? = nil) {
            self.match = match; self.course = course; self.error = error
        }
    }

    /// Picks the module's course (most recently seen) and week 1 (the setting, else derived from the
    /// timetable), then matches. `timetable` is the whole feed; the other arrays may hold every course's rows.
    public static func session(
        _ session: TimetableSession, timetable: [TimetableSession], courses: [BbCourse], contents: [BbContent],
        ai: [BbContentAi], keyDates: [BbKeyDate], overrides: [BbSessionOverride], weekOneStart setting: String?
    ) -> SessionBlackboard {
        guard let code = session.moduleCode, !code.isEmpty,
              let course = courses.filter({ $0.moduleCode == code && $0.removedAt == nil })
                .stableSorted({ compare($1.lastSeenAt, $0.lastSeenAt) }).first
        else { return SessionBlackboard() }
        guard let weekOneStart = setting ?? defaultWeekOneStart(timetable) else {
            return SessionBlackboard(course: course, error: "No timetable to work out university weeks from")
        }
        if session.uid.isEmpty || session.start.isEmpty || session.type.isEmpty { return SessionBlackboard(course: course) }
        let context = MatchContext(
            course: course, contents: contents.filter { $0.courseId == course.id && $0.removedAt == nil }, ai: ai,
            overrides: overrides, keyDates: keyDates, weekOneStart: weekOneStart,
            ordinal: sessionOrdinals(timetable)[session.uid], sessions: timetable.filter { $0.moduleCode == code })
        return SessionBlackboard(match: matchSession(session, context), course: course)
    }
}
