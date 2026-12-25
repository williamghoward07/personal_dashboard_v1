import Foundation

/// The unified "what do I need to do, and when" list (lib/blackboard/work.ts).
public enum WorkLogic {
    // MARK: Categories

    public enum Category: String, Codable, Sendable, Hashable, CaseIterable {
        case summative, formative, test, tutorial
        case sessionTask = "session_task"
        case other
        case lecturePrep = "lecture_prep"

        public var label: String {
            switch self {
            case .summative: "Summative"
            case .formative: "Formative"
            case .test: "Tests"
            case .tutorial: "Tutorial work"
            case .sessionTask: "Session tasks"
            case .other: "Other"
            case .lecturePrep: "Lecture prep"
            }
        }
    }
    public enum Tab: String, Codable, Sendable, Hashable, CaseIterable { case upcoming, pastDue, completed }

    // MARK: Items

    public enum Source: String, Sendable, Hashable { case assignment, keyDate = "key_date", prep, session }
    public enum DoneVia: String, Sendable, Hashable { case blackboard, dashboard, session }
    /// Where an AI key date was found. An announcement only annotates.
    public enum FoundIn: String, Sendable, Hashable { case announcement, content, document }

    public struct AIDate: Sendable, Hashable {
        /// "suggested" or "confirmed".
        public var status: String
        public var from: FoundIn
        public var quote: String
        public var sourceUrl: String?
        public init(status: String, from: FoundIn, quote: String, sourceUrl: String? = nil) {
            self.status = status; self.from = from; self.quote = quote; self.sourceUrl = sourceUrl
        }
    }
    /// An announcement about an item: it annotates, never competes.
    public struct Note: Sendable, Hashable {
        public var keyDateId, title, quote: String
        public var sourceUrl: String?
        public var status: String
        public init(keyDateId: String, title: String, quote: String, sourceUrl: String? = nil, status: String) {
            self.keyDateId = keyDateId; self.title = title; self.quote = quote; self.sourceUrl = sourceUrl; self.status = status
        }
    }
    public struct SetWork: Sendable, Hashable {
        public var keyDateId, title: String
        public var category: Category
        public var status: String
        public var from: FoundIn
        public var quote: String
        public var sourceUrl: String?
        public var done: Bool
        public init(keyDateId: String, title: String, category: Category, status: String, from: FoundIn, quote: String,
                    sourceUrl: String? = nil, done: Bool = false) {
            self.keyDateId = keyDateId; self.title = title; self.category = category; self.status = status
            self.from = from; self.quote = quote; self.sourceUrl = sourceUrl; self.done = done
        }
    }

    public struct WorkItem: Sendable, Hashable, Identifiable {
        /// "bba:<id>", "kd:<id>", "prep:<uid>" or "test:<uid>".
        public var key: String
        public var source: Source
        public var category: Category
        public var moduleCode, courseName: String?
        public var title: String
        /// London day key.
        public var dueOn: String?
        /// ISO instant, when a time is known.
        public var dueAt: String?
        public var done: Bool
        public var doneVia: DoneVia?
        /// AI-found key dates only.
        public var ai: AIDate?
        public var url: String?
        public var bbStatus: String?
        /// Prep and test items keep their session.
        public var session: SessionWithPrep?
        public var assignmentId, keyDateId: String?
        /// An official assignment with no Blackboard due date, dated by this AI key date.
        public var dueFromKeyDateId: String?
        /// Work set for this session that fell on its day; never changes its prep status.
        public var setWork: [SetWork]
        public var notes: [Note]
        public var id: String { key }
        public init(key: String, source: Source, category: Category, moduleCode: String? = nil, courseName: String? = nil,
                    title: String, dueOn: String? = nil, dueAt: String? = nil, done: Bool = false, doneVia: DoneVia? = nil,
                    ai: AIDate? = nil, url: String? = nil, bbStatus: String? = nil, session: SessionWithPrep? = nil,
                    assignmentId: String? = nil, keyDateId: String? = nil, dueFromKeyDateId: String? = nil,
                    setWork: [SetWork] = [], notes: [Note] = []) {
            self.key = key; self.source = source; self.category = category; self.moduleCode = moduleCode
            self.courseName = courseName; self.title = title; self.dueOn = dueOn; self.dueAt = dueAt; self.done = done
            self.doneVia = doneVia; self.ai = ai; self.url = url; self.bbStatus = bbStatus; self.session = session
            self.assignmentId = assignmentId; self.keyDateId = keyDateId; self.dueFromKeyDateId = dueFromKeyDateId
            self.setWork = setWork; self.notes = notes
        }
    }

    /// Blackboard's formative flag first, then the title.
    public static func category(isFormative: Bool?, title: String) -> Category {
        if let isFormative { return isFormative ? .formative : .summative }
        if JSRegex(#"\bsummative\b"#, "i").test(title) { return .summative }
        if JSRegex(#"\bformative\b"#, "i").test(title) { return .formative }
        if JSRegex(#"\b(?:tests?|exams?|examinations?|quiz(?:zes)?)\b"#, "i").test(title) { return .test }
        return .other
    }

    private static func foundIn(_ kd: BbKeyDate) -> FoundIn {
        if kd.announcementId != nil { return .announcement }
        return kd.documentId != nil ? .document : .content
    }
    /// Same category, or either side is the catch-all.
    private static func compatible(_ a: Category, _ b: Category) -> Bool { a == b || a == .other || b == .other }

    /// A `dueAt` on a different London day from its `dueOn` is stale: trust the day and drop the time.
    private static func consistentDueAt(_ dueOn: String?, _ dueAt: String?) -> String? {
        guard let dueAt, !dueAt.isEmpty else { return nil }
        guard let dueOn, !dueOn.isEmpty else { return dueAt }
        return LondonDay.key(of: dueAt) == dueOn ? dueAt : nil
    }

    /// An unconfirmed announcement date whose day has passed: noise, not overdue work.
    public static func isStaleAnnouncementDate(_ kd: BbKeyDate, now: Date) -> Bool {
        kd.status == "suggested" && kd.announcementId != nil && kd.doneAt == nil && kd.dueOn < LondonDay.key(now)
    }

    // MARK: Building

    /// Every work item (toWorkItems).
    public static func toWorkItems(courses: [BbCourse], assignments: [BbAssignment], keyDates: [BbKeyDate],
                                   sessions: [SessionWithPrep], contentUrlById: [String: String] = [:],
                                   announcementUrlById: [String: String] = [:], documentContentId: [String: String] = [:],
                                   now: Date) -> [WorkItem] {
        let courseById = Dictionary(courses.map { ($0.id, $0) }, uniquingKeysWith: { $1 })
        let liveAssignments = Set(assignments.filter { $0.removedAt == nil }.map(\.id))
        let live = keyDates.filter { ($0.status == "suggested" || $0.status == "confirmed") && !isStaleAnnouncementDate($0, now: now) }
        func folds(_ kd: BbKeyDate) -> Bool { kd.assignmentId.map { liveAssignments.contains($0) } ?? false }
        var byAssignment: [String: [BbKeyDate]] = [:]
        for kd in live where folds(kd) { byAssignment[kd.assignmentId!, default: []].append(kd) }

        var items: [WorkItem] = []
        var courseIdOf: [String: String] = [:]
        var assignmentIndex: [String: Int] = [:]

        for a in assignments where a.removedAt == nil {
            let course = courseById[a.courseId]
            let bbDone = a.status == "submitted" || a.status == "graded"
            let dueAt = a.dueAt.flatMap { $0.isEmpty ? nil : $0 }
            // Confirmed first, then the earliest.
            let fold = dueAt != nil ? nil : (byAssignment[a.id] ?? []).stableSorted { x, y in
                let c = (x.status == "confirmed" ? 0 : 1) - (y.status == "confirmed" ? 0 : 1)
                return c != 0 ? c : compare(x.dueOn, y.dueOn)
            }.first
            let row = WorkItem(
                key: "bba:\(a.id)", source: .assignment, category: category(isFormative: a.isFormative, title: a.title),
                moduleCode: course?.moduleCode, courseName: course?.name, title: a.title,
                dueOn: dueAt.map { LondonDay.key(of: $0) ?? "" } ?? fold?.dueOn,
                dueAt: dueAt ?? fold.flatMap { consistentDueAt($0.dueOn, $0.dueAt) },
                done: bbDone || a.doneAt != nil, doneVia: bbDone ? .blackboard : a.doneAt != nil ? .dashboard : nil,
                url: a.url ?? course?.url, bbStatus: a.status, assignmentId: a.id, dueFromKeyDateId: fold?.id)
            assignmentIndex[a.id] = items.count
            courseIdOf[row.key] = a.courseId
            items.append(row)
        }

        func sourceUrl(_ kd: BbKeyDate) -> String? {
            if let id = kd.contentId { return contentUrlById[id] }
            if let id = kd.documentId { return documentContentId[id].flatMap { contentUrlById[$0] } }
            if let id = kd.announcementId { return announcementUrlById[id] }
            return nil
        }

        let courseByCode = Dictionary(courses.compactMap { c in c.moduleCode.map { ($0, c) } }, uniquingKeysWith: { $1 })
        var sessionItems: [WorkItem] = []
        for s in sessions {
            // Same population as assignmentLists: timetable sessions with a module code.
            guard s.source == .timetable, let code = s.moduleCode, !code.isEmpty else { continue }
            let isTest = s.type.jsTrimmed.lowercased() == "test"
            let done = isTest ? SessionLogic.hasEnded(s, now: now) : s.prepDone
            sessionItems.append(WorkItem(
                key: "\(isTest ? "test" : "prep"):\(s.uid)", source: isTest ? .session : .prep,
                category: isTest ? .test : .lecturePrep, moduleCode: code, courseName: courseByCode[code]?.name ?? s.moduleName,
                title: "\(s.moduleName) - \(s.type)", dueOn: LondonDay.key(of: s.start), dueAt: s.start, done: done,
                doneVia: done ? (isTest ? .session : .dashboard) : nil, session: s))
        }

        func setWorkTarget(_ kd: BbKeyDate, _ moduleCode: String?) -> Int? {
            let forType = kd.forSessionType.flatMap { $0.isEmpty ? nil : $0 }
            guard kd.category == "session_task" || kd.category == "tutorial" || forType != nil,
                  let moduleCode, !moduleCode.isEmpty else { return nil }
            let sameDay = sessionItems.indices
                .filter { sessionItems[$0].moduleCode == moduleCode && sessionItems[$0].dueOn == kd.dueOn }
                .stableSorted { compare(sessionItems[$0].dueAt ?? "", sessionItems[$1].dueAt ?? "") }
            let type = BlackboardMatch.normaliseSessionType(kd.forSessionType ?? (kd.category == "tutorial" ? "tutorial" : nil))
            if let type, let match = sameDay.first(where: { BlackboardMatch.normaliseSessionType(sessionItems[$0].session?.type) == type }) {
                return match
            }
            return sameDay.first
        }

        func note(_ kd: BbKeyDate) -> Note {
            Note(keyDateId: kd.id, title: kd.title, quote: kd.quote, sourceUrl: sourceUrl(kd), status: kd.status)
        }
        // Announcement dates that are standalone deadlines: resolved once every primary row exists.
        var announcementRows: [(kd: BbKeyDate, item: WorkItem)] = []

        for kd in live {
            if folds(kd) {
                // The official row wins; an announcement's wording stays reachable from it.
                if let i = assignmentIndex[kd.assignmentId!], kd.announcementId != nil { items[i].notes.append(note(kd)) }
                continue
            }
            let course = courseById[kd.courseId]
            let url = sourceUrl(kd)
            let kdCategory = Category(rawValue: kd.category) ?? .other
            if let t = setWorkTarget(kd, course?.moduleCode) {
                sessionItems[t].setWork.append(SetWork(
                    keyDateId: kd.id, title: kd.title, category: kdCategory, status: kd.status, from: foundIn(kd),
                    quote: kd.quote, sourceUrl: url, done: kd.doneAt != nil))
                continue
            }
            let row = WorkItem(
                key: "kd:\(kd.id)", source: .keyDate, category: kdCategory, moduleCode: course?.moduleCode,
                courseName: course?.name, title: kd.title, dueOn: kd.dueOn, dueAt: consistentDueAt(kd.dueOn, kd.dueAt),
                done: kd.doneAt != nil, doneVia: kd.doneAt != nil ? .dashboard : nil,
                ai: AIDate(status: kd.status, from: foundIn(kd), quote: kd.quote, sourceUrl: url),
                url: url ?? course?.url, keyDateId: kd.id)
            courseIdOf[row.key] = kd.courseId
            if kd.announcementId != nil { announcementRows.append((kd, row)) } else { items.append(row) }
        }

        // Same course, same London day, compatible category: an announcement annotates.
        let primaries = items.indices.filter { items[$0].source == .assignment || items[$0].source == .keyDate }
        for (kd, item) in announcementRows {
            if let p = primaries.first(where: {
                courseIdOf[items[$0].key] == kd.courseId && items[$0].dueOn == item.dueOn && compatible(items[$0].category, item.category)
            }) { items[p].notes.append(note(kd)) } else { items.append(item) }
        }
        return items + sessionItems
    }

    /// What the web's `useWorkItems` passes in, from local rows: timetable sessions from 60 days
    /// back to 300 ahead with their prep state, and each key date's source link.
    public static func items(courses: [BbCourse], assignments: [BbAssignment], keyDates: [BbKeyDate],
                             contents: [BbContent] = [], announcements: [BbAnnouncement] = [],
                             documentContentId: [String: String] = [:], sessions: [TimetableSession],
                             links: [WorkspaceLink] = [], states: [LectureSession] = [], tasks: [SessionTask] = [],
                             workspaces: [Workspace] = [], now: Date) -> [WorkItem] {
        let min = now.addingTimeInterval(-60 * 86_400), max = now.addingTimeInterval(300 * 86_400)
        let inRange = sessions.filter { s in
            guard let start = Instant.parse(s.start), let end = Instant.parse(s.end ?? s.start) else { return false }
            return start < max && end >= min
        }
        func urls(_ pairs: [(String, String?)]) -> [String: String] {
            Dictionary(pairs.compactMap { id, url in url.map { (id, $0) } }, uniquingKeysWith: { $1 })
        }
        return toWorkItems(
            courses: courses, assignments: assignments, keyDates: keyDates,
            sessions: SessionLogic.withPrep(inRange, links: links, states: states, tasks: tasks, workspaces: workspaces, now: now),
            contentUrlById: urls(contents.map { ($0.id, $0.url) }),
            announcementUrlById: urls(announcements.map { ($0.id, $0.url) }),
            documentContentId: documentContentId, now: now)
    }

    // MARK: Lists

    /// `dueAt`, else the end of the London `dueOn` day. Nil when undated.
    public static func dueInstant(dueOn: String?, dueAt: String?) -> Date? {
        if let at = consistentDueAt(dueOn, dueAt) { return Instant.parse(at) }
        guard let dueOn, !dueOn.isEmpty else { return nil }
        return LondonDay.start(LondonDay.shift(dueOn, 1))
    }
    public static func dueInstant(_ item: WorkItem) -> Date? { dueInstant(dueOn: item.dueOn, dueAt: item.dueAt) }

    /// Undone and late. Timetable tests are never late.
    public static func isPastDue(_ item: WorkItem, now: Date) -> Bool {
        if item.done || item.source == .session { return false }
        if item.source == .prep, let session = item.session { return SessionLogic.hasEnded(session, now: now) }
        guard let due = dueInstant(item) else { return false }
        return consistentDueAt(item.dueOn, item.dueAt) != nil ? now > due : now >= due
    }

    public struct WorkLists: Sendable, Hashable {
        public var upcoming, pastDue, completed: [WorkItem]
        public init(upcoming: [WorkItem] = [], pastDue: [WorkItem] = [], completed: [WorkItem] = []) {
            self.upcoming = upcoming; self.pastDue = pastDue; self.completed = completed
        }
        public subscript(_ tab: Tab) -> [WorkItem] {
            switch tab {
            case .upcoming: upcoming
            case .pastDue: pastDue
            case .completed: completed
            }
        }
    }

    private static func byDue(_ direction: Double) -> (WorkItem, WorkItem) -> Int {
        { a, b in
            let da = dueInstant(a), db = dueInstant(b)
            if let da, let db {
                if da != db { return compare(da.timeIntervalSince1970 * direction, db.timeIntervalSince1970 * direction) }
            } else if (da == nil) != (db == nil) {
                return da == nil ? 1 : -1   // undated last either way
            }
            let c = compareText(a.title, b.title)
            return c != 0 ? c : compare(a.key, b.key)
        }
    }

    /// Upcoming (soonest first), Past due (most overdue first), Completed (most recent first).
    /// Lecture prep is placed exactly as `assignmentLists` places it.
    public static func lists(_ items: [WorkItem], now: Date) -> WorkLists {
        let prep = SessionLogic.assignmentLists(items.filter { $0.source == .prep }.compactMap(\.session), now: now)
        var prepTab: [String: Tab] = [:]
        for s in prep.upcoming { prepTab[s.uid] = .upcoming }
        for s in prep.pastDue { prepTab[s.uid] = .pastDue }
        for s in prep.completed { prepTab[s.uid] = .completed }

        var out = WorkLists()
        for item in items {
            let tab: Tab
            if item.source == .prep, let session = item.session {
                guard let placed = prepTab[session.uid] else { continue }
                tab = placed
            } else {
                tab = item.done ? .completed : isPastDue(item, now: now) ? .pastDue : .upcoming
            }
            switch tab {
            case .upcoming: out.upcoming.append(item)
            case .pastDue: out.pastDue.append(item)
            case .completed: out.completed.append(item)
            }
        }
        return WorkLists(upcoming: out.upcoming.stableSorted(byDue(1)), pastDue: out.pastDue.stableSorted(byDue(1)),
                         completed: out.completed.stableSorted(byDue(-1)))
    }

    // MARK: Filters

    /// Nil means all.
    public struct Filter: Sendable, Hashable {
        public var categories: [Category]?
        /// Module codes. Items with no module only show under all.
        public var modules: [String]?
        public init(categories: [Category]? = nil, modules: [String]? = nil) { self.categories = categories; self.modules = modules }
    }

    /// The item's own category, plus those of the work set for it.
    public static func categories(of item: WorkItem) -> [Category] {
        var out = [item.category]
        for w in item.setWork where !out.contains(w.category) { out.append(w.category) }
        return out
    }
    public static func matches(_ item: WorkItem, categories wanted: [Category]) -> Bool {
        categories(of: item).contains { wanted.contains($0) }
    }
    public static func apply(_ filter: Filter, to items: [WorkItem]) -> [WorkItem] {
        items.filter { item in
            (filter.categories.map { matches(item, categories: $0) } ?? true)
                && (filter.modules.map { wanted in item.moduleCode.map { wanted.contains($0) } ?? false } ?? true)
        }
    }

    /// Undone, dated, not yet late, due in the next `days` London days (today included), soonest first.
    public static func dueWithin(_ items: [WorkItem], now: Date, days: Int) -> [WorkItem] {
        let today = LondonDay.key(now), end = addDays(today, days)
        return items.filter { i in
            guard !i.done, let due = i.dueOn else { return false }
            return due >= today && due < end && !isPastDue(i, now: now)
        }.stableSorted(byDue(1))
    }

    // MARK: Sync status

    public enum SyncState: String, Sendable, Hashable { case never, fresh, stale, failed }
    /// A successful sync older than this is stale.
    public static let syncStale: TimeInterval = 48 * 60 * 60

    public struct SyncStatus: Sendable, Hashable {
        public var state: SyncState
        public var lastOkAt: String?
        /// The last successful run's counts.
        public var counts: JSONValue?
        /// The latest run, ok or not.
        public var lastRun: BbSyncRun?
        public init(state: SyncState, lastOkAt: String? = nil, counts: JSONValue? = nil, lastRun: BbSyncRun? = nil) {
            self.state = state; self.lastOkAt = lastOkAt; self.counts = counts; self.lastRun = lastRun
        }
    }

    public static func syncStatus(_ runs: [BbSyncRun], now: Date) -> SyncStatus {
        let sorted = runs.stableSorted { compare($1.finishedAt, $0.finishedAt) }
        let lastOk = sorted.first { $0.ok }
        var status = SyncStatus(state: .never, lastOkAt: lastOk?.finishedAt, counts: lastOk?.counts, lastRun: sorted.first)
        guard let lastRun = sorted.first else { return status }
        if !lastRun.ok { status.state = .failed; return status }
        let age = Instant.parse(lastRun.finishedAt).map { now.timeIntervalSince($0) } ?? 0
        status.state = age > syncStale ? .stale : .fresh
        return status
    }

    // MARK: Editing a key date (work-writes.ts)

    public struct KeyDateEdit: Sendable, Hashable {
        public var dueOn: String
        /// Outer nil keeps the stored London wall time, moved onto the new day; `.some(nil)` clears it.
        public var dueAt: String??
        public var title, category: String?
        public init(dueOn: String, dueAt: String?? = nil, title: String? = nil, category: String? = nil) {
            self.dueOn = dueOn; self.dueAt = dueAt; self.title = title; self.category = category
        }
    }
    public struct EditError: LocalizedError, Sendable, Hashable {
        public let message: String
        public init(_ message: String) { self.message = message }
        public var errorDescription: String? { message }
    }

    /// The `bb_key_dates` columns a correction writes. Editing confirms; `ai_due_on` is never touched.
    public static func editFields(_ edit: KeyDateEdit, storedDueAt: String?, now: Date) throws -> [String: JSONValue] {
        guard isDateKey(edit.dueOn) else { throw EditError("Not a valid date") }
        if case .some(.some(let at)) = edit.dueAt, Instant.parse(at) == nil { throw EditError("Not a valid time") }
        if let c = edit.category, c == "lecture_prep" || Category(rawValue: c) == nil { throw EditError("Unknown category") }
        var fields: [String: JSONValue] = ["due_on": .string(edit.dueOn), "status": "confirmed", "updated_at": .string(Instant.string(now))]
        if let title = edit.title {
            guard !title.jsTrimmed.isEmpty else { throw EditError("A title is required") }
            fields["title"] = .string(title.jsTrimmed)
        }
        if let category = edit.category { fields["category"] = .string(category) }
        if let dueAt = edit.dueAt { fields["due_at"] = JSONValue(dueAt) }
        else { fields["due_at"] = JSONValue(dueAtOnDay(storedDueAt, edit.dueOn)) }
        return fields
    }
}
