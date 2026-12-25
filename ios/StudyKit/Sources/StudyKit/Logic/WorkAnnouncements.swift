import Foundation

// Announcements annotate; they are never the main source (lib/blackboard/announcements.ts, text.ts).

extension WorkLogic {
    public struct AnnouncementView: Sendable, Hashable, Identifiable {
        public var id, courseId: String
        /// Nil for an org course.
        public var moduleCode: String?
        public var courseName, title, bodyText: String
        /// Falls back to when it was first synced.
        public var postedAt: String?
        public var url: String?
        public var read: Bool
        public init(id: String, courseId: String, moduleCode: String? = nil, courseName: String, title: String,
                    bodyText: String = "", postedAt: String? = nil, url: String? = nil, read: Bool = false) {
            self.id = id; self.courseId = courseId; self.moduleCode = moduleCode; self.courseName = courseName
            self.title = title; self.bodyText = bodyText; self.postedAt = postedAt; self.url = url; self.read = read
        }
    }

    /// Whitespace collapsed; cut at a word boundary with an ellipsis.
    public static func excerpt(_ body: String?, max: Int = 160) -> String {
        let text = JSRegex(#"\s+"#).replacingAll(body ?? "", with: " ").jsTrimmed
        let ns = text as NSString
        if ns.length <= max { return text }
        let cut = text.jsSlice(0, max)
        var space = (cut as NSString).range(of: " ", options: [.backwards, .literal]).location
        if ns.character(at: max) == 32 { space = max } else if space == NSNotFound { space = -1 }
        let base = Double(space) > Double(max) * 0.6 ? cut.jsSlice(0, space) : cut
        return JSRegex(#"[\s.,;:!?\-]+$"#).replacingFirst(base, with: "") + "…"
    }

    /// Joins announcements to their course, newest first. Removed rows and unknown courses are dropped.
    public static func announcementViews(_ rows: [BbAnnouncement], courses: [BbCourse]) -> [AnnouncementView] {
        let byId = Dictionary(courses.filter { $0.removedAt == nil }.map { ($0.id, $0) }, uniquingKeysWith: { $1 })
        return newestFirst(rows.compactMap { row in
            guard row.removedAt == nil, let course = byId[row.courseId] else { return nil }
            return AnnouncementView(id: row.id, courseId: row.courseId, moduleCode: course.moduleCode, courseName: course.name,
                                    title: row.title, bodyText: row.bodyText ?? "", postedAt: row.postedAt ?? row.firstSeenAt,
                                    url: row.url, read: row.readAt?.isEmpty == false)
        })
    }

    /// Newest posted first; ties (and missing days) keep a stable order by id.
    public static func newestFirst(_ list: [AnnouncementView]) -> [AnnouncementView] {
        func time(_ a: AnnouncementView) -> Double { Instant.parse(a.postedAt)?.timeIntervalSince1970 ?? 0 }
        return list.stableSorted { a, b in
            let c = compare(time(b), time(a))
            return c != 0 ? c : compare(a.id, b.id)
        }
    }
    public static func unreadCount(_ list: [AnnouncementView]) -> Int { list.filter { !$0.read }.count }
    public static func forModule(_ list: [AnnouncementView], _ moduleCode: String) -> [AnnouncementView] {
        list.filter { $0.moduleCode == moduleCode }
    }

    /// "Today", "Yesterday", "12 Nov" (with the year when it isn't this one), by London day.
    public static func postedDayLabel(_ postedAt: String?, now: Date) -> String {
        guard let date = Instant.parse(postedAt) else { return "" }
        let day = LondonDay.key(date), today = LondonDay.key(now)
        if day == today { return "Today" }
        if day == addDays(today, -1) { return "Yesterday" }
        guard let p = EnglishDate.parts(day) else { return "" }
        let label = "\(p.day) \(EnglishDate.intlShort(p.month))"
        return day.prefix(4) == today.prefix(4) ? label : "\(label) \(p.year)"
    }

    /// The module code, else the course name.
    public static func announcementSource(_ a: AnnouncementView) -> String { a.moduleCode ?? a.courseName }

    /// Drops NUL, which Postgres text columns reject.
    public static func stripNul(_ text: String) -> String { text.replacingOccurrences(of: "\0", with: "", options: .literal) }

    /// At most `max` UTF-16 units without leaving half a surrogate pair.
    public static func safeClip(_ text: String, _ max: Int) -> String {
        if text.utf16.count <= max { return text }
        var units = Array(text.utf16.prefix(max))
        if let last = units.last, (0xD800...0xDBFF).contains(last) { units.removeLast() }
        return String(decoding: units, as: UTF16.self)
    }
    /// Text Postgres will accept. (A Swift String can't hold a lone surrogate.)
    public static func cleanText(_ text: String, max: Int = .max) -> String { safeClip(stripNul(text), max) }
}
