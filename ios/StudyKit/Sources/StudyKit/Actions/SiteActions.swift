import Foundation

/// Calls that only the live site can answer: search, AI, calendar, timetable, OneNote and statements.
extension StudyStore {
    // MARK: Search

    /// The site's search. `ask` also writes an answer from the results (one AI call); plain finding costs little or nothing.
    public func searchSite(_ query: String, ask: Bool) async throws -> (results: [SearchResult], answer: String?) {
        let reply = try await remote.site(SiteRequest(.post, "/api/search", body: ["query": .string(query), "mode": ask ? "ask" : "find"], timeout: 60))
        return (try reply["results"].decode([SearchResult].self), reply["answer"].string)
    }

    // MARK: Capture. These two only make drafts: nothing is written until `confirm`.

    public func extractDrafts(_ text: String) async throws -> [CaptureDraft] {
        try await remote.site(SiteRequest(.post, "/api/brain-dump/extract", body: ["text": .string(text)], timeout: 90)).decode(CaptureExtractResult.self).drafts
    }
    public func extractPerson(_ text: String) async throws -> PeopleExtract {
        try await remote.site(SiteRequest(.post, "/api/people/nl-extract", body: ["text": .string(text)], timeout: 60)).decode(PeopleExtract.self)
    }
    /// Creates a Google Calendar event the user has just confirmed. Needs the site.
    public func createEvent(title: String, date: String, time: String?, notes: String?) async throws {
        _ = try await remote.site(SiteRequest(.post, "/api/capture/confirm", body: ["draft": ["entity": "calendar_event", "title": .string(title), "due_date": .string(date), "due_time": JSONValue(time), "notes": JSONValue(notes)]]))
        dropCalendar()
    }
    @discardableResult
    public func addEducationTask(_ title: String, dueDate: String? = nil, notes: String? = nil, moduleId: String? = nil) -> EducationTask? {
        guard !title.trimmed.isEmpty else { return nil }
        return insert(EducationTask(dueDate: dueDate, moduleId: moduleId, notes: notes.nonBlank, title: title.trimmed), summary: "Add study task “\(title)”")
    }

    // MARK: Calendar and timetable

    private static func calendarKey(_ r: LondonDay.Range) -> String { "calendar-\(r.startKey)-\(r.endKey)" }
    public func refreshCalendar(_ range: LondonDay.Range) async throws {
        try await fetch(SiteRequest(.get, "/api/calendar/range", query: ["timeMin": range.timeMin, "timeMax": range.timeMax]), keepAs: Self.calendarKey(range))
    }
    /// The last fetched events for a range, or nil when it was never fetched: say so, don't show an empty day.
    public func calendarEvents(_ range: LondonDay.Range) -> (events: [CalendarEvent], fetchedAt: Date)? {
        guard let kept = reply(Self.calendarKey(range)), let events = try? kept.value["events"].decode([CalendarEvent].self) else { return nil }
        return (events, kept.fetchedAt)
    }
    private func dropCalendar() { calendarVersion += 1 }

    /// The whole timetable with each session's prep, kept for offline.
    public func refreshTimetable() async throws { try await fetch(SiteRequest(.get, "/api/timetable"), keepAs: "timetable") }

    public func scheduleRoutine(_ id: String, at start: Date) async throws {
        _ = try await remote.site(SiteRequest(.post, "/api/routines/schedule", body: ["routine_id": .string(id), "start_at": .string(Instant.string(start))]))
        dropCalendar(); await refresh([RoutineInstance.self])
    }
    public func removeRoutineInstance(_ id: String) async throws {
        _ = try await remote.site(SiteRequest(.delete, "/api/routines/instances/\(id)"))
        dropCalendar(); await refresh([RoutineInstance.self])
    }
    public func confirmTimeBlock(title: String, start: Date, minutes: Int, notes: String? = nil) async throws {
        _ = try await remote.site(SiteRequest(.post, "/api/timeblock/confirm", body: ["title": .string(title), "start_at": .string(Instant.string(start)), "durationMinutes": .init(minutes), "notes": JSONValue(notes)]))
        dropCalendar()
    }

    // MARK: OneNote (read-only) and statements

    public struct OneNotePage: Codable, Sendable, Hashable, Identifiable {
        public var id: String, title: String?, links: Links?
        public struct Links: Codable, Sendable, Hashable {
            public var oneNoteClientUrl: Link?, oneNoteWebUrl: Link?
            public struct Link: Codable, Sendable, Hashable { public var href: String; public init(href: String) { self.href = href } }
            public init(oneNoteClientUrl: Link?, oneNoteWebUrl: Link?) { self.oneNoteClientUrl = oneNoteClientUrl; self.oneNoteWebUrl = oneNoteWebUrl }
        }
        public init(id: String, title: String?, links: Links?) { self.id = id; self.title = title; self.links = links }
    }
    public func oneNotePages(section: String) async throws -> [OneNotePage] {
        try await fetch(SiteRequest(.get, "/api/microsoft/onenote/pages", query: ["sectionId": section]), keepAs: "onenote-\(section)")["pages"].decode([OneNotePage].self)
    }
    public func parseStatement(_ pdf: Data, fileName: String, year: Int) async throws -> StatementParseResponse {
        try await remote.upload(path: "/api/money/statement-import/parse", field: "file", fileName: fileName, mimeType: "application/pdf", data: pdf, fields: ["statementYear": "\(year)"]).decode(StatementParseResponse.self)
    }
    public func commitStatement(account: String, fileName: String, rows: [StatementCommitRow]) async throws -> StatementCommitResponse {
        let reply = try await remote.site(SiteRequest(.post, "/api/money/statement-import/commit", body: ["accountId": .string(account), "originalFilename": .string(fileName), "rows": try JSONValue(encoding: rows)], timeout: 60))
        await refresh([MoneyTransaction.self])
        return try reply.decode(StatementCommitResponse.self)
    }
}
