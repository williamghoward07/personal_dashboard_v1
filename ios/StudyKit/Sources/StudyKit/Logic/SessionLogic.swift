import Foundation

/// One occurrence from the timetable feed, as `/api/timetable` sends it. `uid` is its identity.
public struct TimetableSession: Codable, Sendable, Hashable, Identifiable, TimetabledSession {
    public var uid: String
    /// The raw SUMMARY, e.g. "GEOG1081: Physical Geography - Lecture".
    public var title: String
    public var moduleCode: String?
    public var moduleName: String
    /// "Lecture", "Seminar", "Online Session"… whatever follows the last " - ".
    public var type: String
    public var start: String
    public var end: String?
    public var location: String?
    public var id: String { uid }
    public init(uid: String, title: String, moduleCode: String? = nil, moduleName: String, type: String,
                start: String, end: String? = nil, location: String? = nil) {
        self.uid = uid; self.title = title; self.moduleCode = moduleCode; self.moduleName = moduleName
        self.type = type; self.start = start; self.end = end; self.location = location
    }
}

/// What both session shapes share.
public protocol TimetabledSession {
    var uid: String { get }
    var moduleCode: String? { get }
    var moduleName: String { get }
    var type: String { get }
    var start: String { get }
    var end: String? { get }
    var location: String? { get }
}

/// A session with what has been recorded about it.
public struct SessionWithPrep: Codable, Sendable, Hashable, Identifiable, TimetabledSession {
    public var uid, title: String
    public var moduleCode: String?
    public var moduleName, type, start: String
    public var end, location: String?
    public var source: SessionLogic.Source
    /// Always true for the timetable; a Google event's "track prep" switch.
    public var tracked: Bool
    /// Readings filed in a workspace (`workspace_links.session_uid`).
    public var readings: SessionLogic.Count
    public var tasks: SessionLogic.TaskCounts
    /// Prep handed in with Mark as done.
    public var prepDone: Bool
    /// When it was handed in. Nil for a Google event.
    public var prepDoneAt: String?
    public var notesDone: Bool
    public var note: String?
    /// Left half of the light: readings and prep tasks, green only once handed in.
    public var status: SessionLogic.PrepStatus
    /// Right half: concepts to review, or marked done.
    public var postStatus: SessionLogic.PostStatus
    /// The module workspace for `moduleCode`, if one exists.
    public var workspaceId: String?
    public var id: String { uid }

    public init(_ s: TimetableSession, source: SessionLogic.Source = .timetable, tracked: Bool = true,
                readings: SessionLogic.Count = .init(), tasks: SessionLogic.TaskCounts = .init(), prepDone: Bool = false,
                prepDoneAt: String? = nil, notesDone: Bool = false, note: String? = nil,
                status: SessionLogic.PrepStatus = .red, postStatus: SessionLogic.PostStatus = .pending, workspaceId: String? = nil) {
        uid = s.uid; title = s.title; moduleCode = s.moduleCode; moduleName = s.moduleName; type = s.type
        start = s.start; end = s.end; location = s.location
        self.source = source; self.tracked = tracked; self.readings = readings; self.tasks = tasks
        self.prepDone = prepDone; self.prepDoneAt = prepDoneAt; self.notesDone = notesDone; self.note = note
        self.status = status; self.postStatus = postStatus; self.workspaceId = workspaceId
    }

    public var session: TimetableSession {
        TimetableSession(uid: uid, title: title, moduleCode: moduleCode, moduleName: moduleName, type: type,
                         start: start, end: end, location: location)
    }
}

/// Timetable sessions and their prep state (lib/timetable/session.ts, format.ts).
public enum SessionLogic {
    /// Red = nothing added; amber = added but not handed in; green = marked as done.
    public enum PrepStatus: String, Codable, Sendable, Hashable, CaseIterable { case red, amber, green }
    /// The after-session half: `pending` until prep is handed in (and the session has ended).
    public enum PostStatus: String, Codable, Sendable, Hashable, CaseIterable { case pending, red, amber, green }
    public enum Source: String, Codable, Sendable, Hashable { case timetable, calendar }

    public struct Count: Codable, Sendable, Hashable {
        public var done, total: Int
        public init(done: Int = 0, total: Int = 0) { self.done = done; self.total = total }
    }
    public struct TaskCounts: Codable, Sendable, Hashable {
        /// Tasks before the session.
        public var prep: Count
        /// Concepts to review after it.
        public var post: Count
        public init(prep: Count = .init(), post: Count = .init()) { self.prep = prep; self.post = post }
    }
    /// What is recorded about one tracked Google event.
    public struct TrackedPrep: Codable, Sendable, Hashable {
        public var uid: String
        public var tasks: TaskCounts
        public var prepDone, notesDone: Bool
        public var note: String?
        public init(uid: String, tasks: TaskCounts = .init(), prepDone: Bool = false, notesDone: Bool = false, note: String? = nil) {
            self.uid = uid; self.tasks = tasks; self.prepDone = prepDone; self.notesDone = notesDone; self.note = note
        }
    }
    public struct Title: Sendable, Hashable {
        public var moduleCode: String?
        public var moduleName, type: String
        public init(moduleCode: String?, moduleName: String, type: String) {
            self.moduleCode = moduleCode; self.moduleName = moduleName; self.type = type
        }
    }

    // MARK: Parsing and status

    private static let titleRe = JSRegex(#"^\s*([A-Z]{4}\d{4})\s*:\s*(.+?)\s*$"#)

    /// "GEOG1081: Physical Geography - Lecture" → code, name, type.
    public static func parseSessionTitle(_ summary: String) -> Title {
        let text = summary.jsTrimmed
        let match = titleRe.exec(text)
        let rest = match?[2] ?? text
        let dash = rest.range(of: " - ", options: [.backwards, .literal])
        var name = String(dash.map { rest[..<$0.lowerBound] } ?? rest[...]).jsTrimmed
        // Uncoded events repeat their name: "Welcome Talks: Welcome Talks".
        let halves = name.components(separatedBy: ": ")
        if match == nil, halves.count == 2, halves[0] == halves[1] { name = halves[0] }
        let type = dash.map { String(rest[$0.upperBound...]).jsTrimmed } ?? ""
        return Title(moduleCode: match?[1], moduleName: name.isEmpty ? text : name, type: type.isEmpty ? "Session" : type)
    }

    public static func addCounts(_ a: Count, _ b: Count) -> Count { Count(done: a.done + b.done, total: a.total + b.total) }

    /// `items` is readings and prep tasks together: only green once handed in.
    public static func prepStatus(_ items: Count, prepDone: Bool) -> PrepStatus {
        if prepDone { return .green }
        return items.total == 0 ? .red : .amber
    }

    /// Follow-up is optional: only one that was added keeps the light from going green.
    public static func postStatus(_ concepts: Count, notesDone: Bool, prepDone: Bool, ended: Bool) -> PostStatus {
        if !prepDone { return .pending }
        if notesDone { return .green }
        if concepts.total > 0 { return concepts.done >= concepts.total ? .green : .amber }
        return ended ? .green : .pending
    }

    static func endTime(_ start: String, _ end: String?) -> Date? { Instant.parse(end ?? start) }

    public static func hasEnded(start: String, end: String?, now: Date) -> Bool {
        endTime(start, end).map { $0 < now } ?? false
    }
    public static func hasEnded(_ s: some TimetabledSession, now: Date) -> Bool { hasEnded(start: s.start, end: s.end, now: now) }

    /// Ended without prep handed in. Follow-up never makes a session overdue.
    public static func isOverdue(_ s: SessionWithPrep, now: Date) -> Bool { hasEnded(s, now: now) && s.status != .green }

    public static func prepLabel(_ status: PrepStatus) -> String {
        switch status {
        case .red: "No prep added"
        case .amber: "Not handed in"
        case .green: "Done"
        }
    }
    public static func postLabel(_ status: PostStatus) -> String {
        switch status {
        case .pending: "Follow-up once handed in"
        case .red: "Follow-up not done"
        case .amber: "Concepts to review"
        case .green: "Follow-up done"
        }
    }
    /// Accent name for the light.
    public static func prepAccent(_ status: PrepStatus) -> String {
        switch status {
        case .red: "crimson"
        case .amber: "amber"
        case .green: "mint"
        }
    }
    public static func postAccent(_ status: PostStatus) -> String {
        PrepStatus(rawValue: status.rawValue).map(prepAccent) ?? "neutral"
    }

    // MARK: Joining rows

    public static func countReadings(_ links: [WorkspaceLink]) -> [String: Count] {
        var counts: [String: Count] = [:]
        for link in links {
            guard let uid = link.sessionUid, !uid.isEmpty else { continue }
            counts[uid, default: Count()].total += 1
            if link.completedAt != nil { counts[uid]!.done += 1 }
        }
        return counts
    }

    public static func countTasks(_ tasks: [SessionTask]) -> [String: TaskCounts] {
        var counts: [String: TaskCounts] = [:]
        for task in tasks {
            let one = Count(done: task.doneAt == nil ? 0 : 1, total: 1)
            var c = counts[task.sessionUid] ?? TaskCounts()
            if task.phase == "post" { c.post = addCounts(c.post, one) } else { c.prep = addCounts(c.prep, one) }
            counts[task.sessionUid] = c
        }
        return counts
    }

    public static func withPrep(_ sessions: [TimetableSession], readings: [String: Count], tasks: [String: TaskCounts] = [:],
                                states: [String: LectureSession], workspaceByCode: [String: String], now: Date) -> [SessionWithPrep] {
        sessions.map { session in
            let count = readings[session.uid] ?? Count()
            let taskCounts = tasks[session.uid] ?? TaskCounts()
            let state = states[session.uid]
            let prepDone = state?.prepDoneAt?.isEmpty == false
            let notesDone = state?.notesDoneAt?.isEmpty == false
            return SessionWithPrep(
                session, readings: count, tasks: taskCounts, prepDone: prepDone, prepDoneAt: state?.prepDoneAt,
                notesDone: notesDone, note: state?.note, status: prepStatus(addCounts(count, taskCounts.prep), prepDone: prepDone),
                postStatus: postStatus(taskCounts.post, notesDone: notesDone, prepDone: prepDone, ended: hasEnded(session, now: now)),
                workspaceId: session.moduleCode.flatMap { workspaceByCode[$0] })
        }
    }

    /// Module code → workspace id, ignoring archived workspaces.
    public static func workspaceByCode(_ workspaces: [Workspace]) -> [String: String] {
        Dictionary(workspaces.compactMap { w in
            guard w.archivedAt == nil, let code = w.moduleCode, !code.isEmpty else { return nil }
            return (code, w.id)
        }, uniquingKeysWith: { $1 })
    }

    /// The server's join (app/api/timetable/route.ts), from local rows.
    public static func withPrep(_ sessions: [TimetableSession], links: [WorkspaceLink], states: [LectureSession],
                                tasks: [SessionTask], workspaces: [Workspace], now: Date) -> [SessionWithPrep] {
        withPrep(sessions, readings: countReadings(links), tasks: countTasks(tasks),
                 states: Dictionary(states.map { ($0.uid, $0) }, uniquingKeysWith: { $1 }),
                 workspaceByCode: workspaceByCode(workspaces), now: now)
    }

    // MARK: Google events

    private static let calendarPrefix = "gcal:"

    /// Prefixed so it can never collide with an ICS UID.
    public static func calendarEventUid(_ eventId: String) -> String { calendarPrefix + eventId }
    public static func isCalendarEventUid(_ uid: String) -> Bool { uid.hasPrefix(calendarPrefix) }

    public static func trackedPrep(_ states: [LectureSession], tasks: [String: TaskCounts]) -> [TrackedPrep] {
        states.filter { $0.tracked && isCalendarEventUid($0.uid) }.map { row in
            TrackedPrep(uid: row.uid, tasks: tasks[row.uid] ?? TaskCounts(), prepDone: row.prepDoneAt?.isEmpty == false,
                        notesDone: row.notesDoneAt?.isEmpty == false, note: row.note)
        }
    }

    /// A Google event as a session. Untracked (no prep) it's a normal event whose popover offers the switch.
    public static func calendarEventSession(_ event: CalendarEvent, prep: TrackedPrep?, now: Date) -> SessionWithPrep {
        let tasks = prep?.tasks ?? TaskCounts()
        let prepDone = prep?.prepDone ?? false, notesDone = prep?.notesDone ?? false
        let session = TimetableSession(uid: calendarEventUid(event.id), title: event.title, moduleName: event.title,
                                       type: "Event", start: event.start, end: event.end)
        return SessionWithPrep(
            session, source: .calendar, tracked: prep != nil, tasks: tasks, prepDone: prepDone, notesDone: notesDone,
            note: prep?.note, status: prepStatus(tasks.prep, prepDone: prepDone),
            postStatus: postStatus(tasks.post, notesDone: notesDone, prepDone: prepDone, ended: hasEnded(session, now: now)))
    }

    /// The same, from local rows.
    public static func calendarEventSession(_ event: CalendarEvent, states: [LectureSession], tasks: [SessionTask],
                                            now: Date) -> SessionWithPrep {
        let uid = calendarEventUid(event.id)
        let prep = trackedPrep(states.filter { $0.uid == uid }, tasks: countTasks(tasks)).first
        return calendarEventSession(event, prep: prep, now: now)
    }

    // MARK: Grouping

    public struct ModuleGroup<S: TimetabledSession>: Identifiable {
        public let code, name: String
        public var sessions: [S]
        public var id: String { code }
        public init(code: String, name: String, sessions: [S]) { self.code = code; self.name = name; self.sessions = sessions }
    }

    /// Sessions with a module code, grouped by code (sorted), each in start order.
    public static func groupByModule<S: TimetabledSession>(_ sessions: [S]) -> [ModuleGroup<S>] {
        var groups: [String: ModuleGroup<S>] = [:]
        for s in sessions {
            guard let code = s.moduleCode, !code.isEmpty else { continue }
            groups[code, default: ModuleGroup(code: code, name: s.moduleName, sessions: [])].sessions.append(s)
        }
        return groups.values.sorted { $0.code < $1.code }.map {
            ModuleGroup(code: $0.code, name: $0.name, sessions: soonestFirst($0.sessions))
        }
    }

    private static func soonestFirst<S: TimetabledSession>(_ list: [S]) -> [S] { list.stableSorted { compare($0.start, $1.start) } }
    private static func latestFirst<S: TimetabledSession>(_ list: [S]) -> [S] { list.stableSorted { compare($1.start, $0.start) } }

    /// Upcoming (not yet ended) soonest first, past latest first.
    public static func splitByTime<S: TimetabledSession>(_ sessions: [S], now: Date) -> (upcoming: [S], past: [S]) {
        (soonestFirst(sessions.filter { endTime($0.start, $0.end).map { $0 >= now } ?? false }),
         latestFirst(sessions.filter { hasEnded($0, now: now) }))
    }

    public static func countByStatus(_ sessions: [SessionWithPrep]) -> [PrepStatus: Int] {
        var counts: [PrepStatus: Int] = [.red: 0, .amber: 0, .green: 0]
        for s in sessions { counts[s.status, default: 0] += 1 }
        return counts
    }

    public enum AssignmentTab: String, Sendable, Hashable, CaseIterable { case upcoming, pastDue, completed, history }
    public struct AssignmentLists: Sendable, Hashable {
        public let upcoming, pastDue, completed, history: [SessionWithPrep]
        public init(upcoming: [SessionWithPrep], pastDue: [SessionWithPrep], completed: [SessionWithPrep], history: [SessionWithPrep]) {
            self.upcoming = upcoming; self.pastDue = pastDue; self.completed = completed; self.history = history
        }
        public subscript(_ tab: AssignmentTab) -> [SessionWithPrep] {
            switch tab {
            case .upcoming: upcoming
            case .pastDue: pastDue
            case .completed: completed
            case .history: history
            }
        }
    }

    /// Module sessions as Teams lists assignments.
    public static func assignmentLists(_ sessions: [SessionWithPrep], now: Date) -> AssignmentLists {
        let coded = sessions.filter { $0.moduleCode?.isEmpty == false }
        return AssignmentLists(
            upcoming: soonestFirst(coded.filter { !$0.prepDone && !hasEnded($0, now: now) }),
            pastDue: latestFirst(coded.filter { !$0.prepDone && hasEnded($0, now: now) }),
            completed: latestFirst(coded.filter { $0.prepDone }),
            history: latestFirst(coded.filter { $0.prepDone || hasEnded($0, now: now) }))
    }

    // MARK: Display (Europe/London)

    public static func formatTime(start: String, end: String?) -> String {
        func time(_ iso: String) -> String { Instant.parse(iso).map(LondonDay.time) ?? "Invalid Date" }
        if let end, !end.isEmpty { return "\(time(start))–\(time(end))" }
        return time(start)
    }
    /// "Mon 19 Oct"
    public static func formatDay(_ iso: String) -> String {
        guard let date = Instant.parse(iso), let p = EnglishDate.parts(LondonDay.key(date)) else { return "Invalid Date" }
        return "\(EnglishDate.shortWeekday(p.weekday)) \(p.day) \(EnglishDate.intlShort(p.month))"
    }
    /// "Mon 19 Oct · 16:00–17:00 · W103"
    public static func meta(_ s: some TimetabledSession) -> String {
        [formatDay(s.start), formatTime(start: s.start, end: s.end), s.location ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

extension SessionLogic.ModuleGroup: Sendable where S: Sendable {}
