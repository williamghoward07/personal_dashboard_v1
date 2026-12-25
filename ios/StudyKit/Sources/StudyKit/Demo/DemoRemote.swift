import Foundation

/// A whole pretend account in memory, so the app can be tried without signing in. It answers the same calls as `LiveRemote`,
/// accepts every write, and never touches the network, the Keychain or the disk.
public actor DemoRemote: StudyRemote {
    private var tables: [String: [JSONValue]]
    private let now: @Sendable () -> Date
    private var timer: (group: String, workspace: String, label: String?, started: Date, runningFrom: Date?, banked: TimeInterval)?
    private var events: [CalendarEvent]
    /// Set to behave as if there were no connection.
    public private(set) var isOffline = false

    public init(now: @escaping @Sendable () -> Date = { Date() }) {
        self.now = now
        let demo = DemoData(now: now())
        tables = demo.tables; events = demo.events
    }
    public func setOffline(_ offline: Bool) { isOffline = offline }
    private func connect() throws { if isOffline { throw StudyError.offline } }

    public func rows(table: String, columns: String, orderedBy key: String) async throws -> [JSONValue] { try connect(); return tables[table] ?? [] }

    // MARK: Writes

    public func perform(_ write: RemoteWrite) async throws {
        try connect()
        switch write {
        case .insert(let table, let rows, let conflict, let merge):
            let keys = conflict.split(separator: ",").map(String.init).filter { $0 != "user_id" }
            for row in rows {
                var fields = row.object ?? [:]
                if fields["id"] == nil, table != UserSettingsRow.table { fields["id"] = .string(newID()) }
                let match = tables[table]?.firstIndex { old in keys.allSatisfy { old[$0] == .object(fields)[$0] } }
                if let match { if merge { fields["id"] = tables[table]![match]["id"]; tables[table]![match] = .object((tables[table]![match].object ?? [:]).merging(fields) { $1 }) } }
                else { tables[table, default: []].append(.object(fields)) }
            }
        case .update(let table, let key, let id, let fields):
            for i in (tables[table] ?? []).indices where tables[table]![i][key] == .string(id) {
                tables[table]![i] = .object((tables[table]![i].object ?? [:]).merging(fields) { $1 })
            }
        case .delete(let table, let match):
            for row in (tables[table] ?? []).filter({ row in match.allSatisfy { row[$0.key] == .string($0.value) } }) { remove(table, row["id"].string ?? "") }
        case .deleteTodo(let id): remove(Todo.table, id)
        case .rpc(let name, let arguments): _ = try await rpc(name, arguments)
        case .site(let path, let body): _ = try await site(SiteRequest(.post, path, body: body))
        }
    }

    private func remove(_ table: String, _ id: String) {
        if table == WorkspaceFolder.table {   // a trigger moves the contents up a level
            let up = all(WorkspaceFolder.self).first { $0.id == id }?.parentId
            for (child, column) in [(WorkspaceFolder.table, "parent_id"), (Workspace.table, "folder_id")] {
                for i in (tables[child] ?? []).indices where tables[child]![i][column] == .string(id) {
                    tables[child]![i] = .object((tables[child]![i].object ?? [:]).merging([column: JSONValue(up)]) { $1 })
                }
            }
        }
        tables[table]?.removeAll { $0["id"] == .string(id) }
        for child in Relations.children[table] ?? [] {
            for row in (tables[child.table] ?? []).filter({ $0[child.column] == .string(id) }) {
                guard let key = row["id"].string else { continue }
                if child.cascades { remove(child.table, key) } else if let i = tables[child.table]?.firstIndex(where: { $0["id"] == .string(key) }) {
                    tables[child.table]![i] = .object((row.object ?? [:]).merging([child.column: .null]) { $1 })
                }
            }
        }
    }

    private func add(_ row: some StudyRow) { if let json = try? JSONValue(encoding: row) { tables[type(of: row).table, default: []].append(json) } }
    private func all<T: StudyRow>(_ type: T.Type) -> [T] { (tables[T.table] ?? []).compactMap { try? $0.decode(T.self) } }

    // MARK: Database functions

    public func rpc(_ name: String, _ a: [String: JSONValue]) async throws -> JSONValue {
        try connect()
        let now = now()
        switch name {
        case "set_habit_step_check":
            guard let step = all(HabitStep.self).first(where: { $0.id == a["p_step"]?.string }), let day = a["p_day"]?.string else { return .null }
            let mine = { (r: JSONValue, column: String) in r["habit_id"] == .string(step.habitId) && r[column] == .string(day) }
            tables[HabitStepCheck.table]?.removeAll { mine($0, "checked_on") && $0["step_id"] == .string(step.id) }
            if a["p_checked"]?.bool == true { add(HabitStepCheck(checkedOn: day, habitId: step.habitId, stepId: step.id, createdAt: Instant.string(now))) }
            let steps = all(HabitStep.self).filter { $0.habitId == step.habitId }, core = steps.contains(where: \.isCore) ? steps.filter(\.isCore) : steps
            let ticked = Set(all(HabitStepCheck.self).filter { $0.habitId == step.habitId && $0.checkedOn == day }.map(\.stepId))
            let logged = (tables[HabitCompletion.table] ?? []).contains { mine($0, "completed_on") }
            if core.allSatisfy({ ticked.contains($0.id) }) { if !logged { add(HabitCompletion(completedOn: day, habitId: step.habitId, createdAt: Instant.string(now))) } }
            else if core.contains(where: { $0.id == step.id }) { tables[HabitCompletion.table]?.removeAll { mine($0, "completed_on") } }
            return .null
        case "get_or_create_bible_passage":
            guard let book = a["p_book"]?.string, let chapter = a["p_chapter"]?.int else { return .null }
            let from = a["p_verse_start"]?.int, to = a["p_verse_end"]?.int
            if let known = all(BiblePassage.self).first(where: { $0.book == book && $0.chapter == chapter && $0.verseStart == from && $0.verseEnd == to }) { return .string(known.id) }
            let passage = BiblePassage(book: book, chapter: chapter, verseEnd: to, verseStart: from, createdAt: Instant.string(now))
            add(passage); return .string(passage.id)
        case "import_bible_study":
            if all(BibleStudy.self).contains(where: { $0.status == "active" }) { throw StudyError.server(status: 409, message: "bible_studies_one_active") }
            let study = BibleStudy(details: a["p_study"]?["description"].string, startedAt: Instant.string(now), title: a["p_study"]?["title"].string ?? "Study", createdAt: Instant.string(now))
            add(study)
            for (i, s) in (a["p_study"]?["sessions"].array ?? []).enumerated() {
                let p = s["passage"]
                let passage = try await rpc("get_or_create_bible_passage", ["p_book": p["book"], "p_chapter": p["chapter"], "p_verse_start": p["verse_start"], "p_verse_end": p["verse_end"]]).string ?? ""
                let session = BibleStudySession(passageId: passage, sessionNumber: s["session_number"].int ?? i + 1, studyId: study.id, title: s["title"].string, createdAt: Instant.string(now))
                add(session)
                for (n, q) in (s["questions"].array ?? []).enumerated() { add(BibleSessionQuestion(position: n + 1, questionText: q.string ?? "", sessionId: session.id)) }
            }
            return .string(study.id)
        case "time_breakdown":
            let manual = all(WorkspaceTimeLog.self).filter { (a["p_workspace_id"]?.string).map($0.workspaceId.elementsEqual) ?? true && $0.day >= a["p_from"]?.string ?? "" && $0.day <= a["p_to"]?.string ?? "9" }.map(\.minutes).reduce(0, +) * 60
            return ["total": .init(manual), "timer": 0, "manual": .init(manual)]
        case "timer_active": return ["session": timerJSON(now)]
        case "timer_start", "timer_switch":
            if name == "timer_start", timer != nil { return ["conflict": true, "session": timerJSON(now)] }
            timer = (newID(), a["p_workspace_id"]?.string ?? "", a["p_label"]?.string, now, now, 0)
            return ["conflict": false, "session": timerJSON(now)]
        case "timer_pause", "timer_resume", "timer_stop", "timer_discard", "timer_checkin":
            guard var t = timer else { throw StudyError.server(status: 400, message: "no_open_session") }
            if name == "timer_pause" { t.banked += t.runningFrom.map { now.timeIntervalSince($0) } ?? 0; t.runningFrom = nil }
            if name == "timer_resume" { t.runningFrom = now }
            timer = t
            if name == "timer_stop" {
                let end = a["p_trim_to"]?.string.flatMap(Instant.parse) ?? now
                let seconds = t.banked + (t.runningFrom.map { end.timeIntervalSince($0) } ?? 0)
                if seconds >= 60 { add(WorkspaceTimeLog(day: LondonDay.key(now), minutes: Int(seconds / 60), note: t.label, workspaceId: t.workspace, createdAt: Instant.string(now))) }
            }
            if name == "timer_stop" || name == "timer_discard" { timer = nil }
            return .null
        default: throw StudyError.server(status: 404, message: "Demo mode has no \(name).")
        }
    }

    private func timerJSON(_ now: Date) -> JSONValue {
        guard let t = timer else { return .null }
        let seconds = t.banked + (t.runningFrom.map { now.timeIntervalSince($0) } ?? 0)
        let title = all(Workspace.self).first { $0.id == t.workspace }?.title
        return (try? JSONValue(encoding: TimerSession(sessionGroupId: t.group, workspaceId: t.workspace, workspaceTitle: title, label: t.label, state: t.runningFrom == nil ? "paused" : "running",
                                                      startedAt: Instant.string(t.started), runningSeconds: Int(seconds)))) ?? .null
    }

    // MARK: The site

    public func site(_ request: SiteRequest) async throws -> JSONValue {
        try connect()
        let body = request.body ?? .null, now = now()
        switch (request.method, request.path) {
        case (.get, "/api/timetable"): return ["sessions": try JSONValue(encoding: DemoData(now: now).timetable), "tracked": [], "setupNeeded": false]
        case (.get, "/api/calendar/range"), (.get, "/api/calendar/today"):
            let from = request.query["timeMin"].flatMap(Instant.parse) ?? LondonDay.date(LondonDay.key(now), "00:00") ?? now
            let to = request.query["timeMax"].flatMap(Instant.parse) ?? from.addingTimeInterval(86_400)
            return ["events": try JSONValue(encoding: events.filter { e in
                guard let start = Instant.parse(e.start) ?? LondonDay.date(e.start, "00:00") else { return false }
                return start < to && (e.end.flatMap { Instant.parse($0) ?? LondonDay.date($0, "00:00") } ?? start.addingTimeInterval(1)) > from
            })]
        case (.post, "/api/capture/confirm"):
            let draft = body["draft"], day = draft["due_date"].string ?? LondonDay.key(now)
            addEvent(draft["title"].string ?? "Event", day: day, time: draft["due_time"].string, minutes: 60)
            return ["ok": true]
        case (.post, "/api/timeblock/confirm"):
            if let start = body["start_at"].string.flatMap(Instant.parse) { addEvent(body["title"].string ?? "Block", start: start, minutes: body["durationMinutes"].int ?? 30) }
            return ["ok": true]
        case (.post, "/api/routines/schedule"):
            guard let routine = all(Routine.self).first(where: { $0.id == body["routine_id"].string }), let start = body["start_at"].string.flatMap(Instant.parse) else { return .null }
            let minutes = all(RoutineStep.self).filter { $0.routineId == routine.id }.map(\.durationMinutes).reduce(0, +)
            let id = addEvent(routine.name, start: start, minutes: minutes)
            add(RoutineInstance(durationMinutes: minutes, googleEventId: id, routineColour: routine.colour, routineId: routine.id, routineName: routine.name, startAt: Instant.string(start), createdAt: Instant.string(now)))
            return ["ok": true]
        case (.delete, let path) where path.hasPrefix("/api/routines/instances/"):
            let id = String(path.split(separator: "/").last ?? "")
            if let instance = all(RoutineInstance.self).first(where: { $0.id == id }) { events.removeAll { $0.id == instance.googleEventId } }
            remove(RoutineInstance.table, id)
            return ["ok": true]
        case (.get, "/api/starling/balance"): return DemoData.balances
        case (.post, "/api/search"):
            let query = body["query"].string ?? "", results = LocalSearch.run(query: query, in: corpus(), now: now)
            let answer: JSONValue = body["mode"] == "ask" ? .string(results.isEmpty ? "I couldn't find anything about that." : "I found \(results.count) things. The closest is “\(results[0].title)”. (Demo mode writes this without AI.)") : .null
            return ["results": try JSONValue(encoding: results), "answer": answer]
        case (.post, "/api/brain-dump/extract"):
            // One todo per line stands in for the AI.
            let lines = (body["text"].string ?? "").split(whereSeparator: \.isNewline).map { String($0).trimmed }.filter { !$0.isEmpty }
            return ["drafts": try JSONValue(encoding: lines.map { CaptureDraft(kind: .todo, act: CaptureActFields(title: $0, dueDate: $0.localizedCaseInsensitiveContains("tomorrow") ? LondonDay.shift(LondonDay.key(now), 1) : nil)) })]
        case (.post, "/api/people/nl-extract"):
            return try JSONValue(encoding: PeopleExtract(intent: .newPerson, person: CaptureExtractedPerson(fullName: (body["text"].string ?? "").split(separator: " ").prefix(2).joined(separator: " "))))
        case (.get, "/api/microsoft/onenote/pages"): return ["pages": [["id": "demo-1", "title": "Week 9: river terraces"], ["id": "demo-2", "title": "Week 8: glacial landforms"]]]
        case (.get, "/api/microsoft/onenote/sections"): return ["sections": []]
        case (.post, "/api/microsoft/todo/pull"): return ["state": "ok", "syncedAt": .string(Instant.string(now))]
        case (.post, "/api/instagram/import"): return ["added": 0]
        case (.post, _): return ["ok": true]
        default: throw StudyError.server(status: 404, message: "Demo mode has no answer for this.")
        }
    }

    public func upload(path: String, field: String, fileName: String, mimeType: String, data: Data, fields: [String: String]) async throws -> JSONValue {
        throw StudyError.server(status: 501, message: "Demo mode can't read files.")
    }

    @discardableResult
    private func addEvent(_ title: String, start: Date, minutes: Int) -> String {
        let event = CalendarEvent(id: "demo-\(newID())", title: title, allDay: false, start: Instant.string(start), end: Instant.string(start.addingTimeInterval(Double(minutes) * 60)))
        events.append(event); return event.id
    }
    private func addEvent(_ title: String, day: String, time: String?, minutes: Int) {
        if let time, let start = LondonDay.date(day, time) { addEvent(title, start: start, minutes: minutes) }
        else { events.append(CalendarEvent(id: "demo-\(newID())", title: title, allDay: true, start: day, end: LondonDay.shift(day, 1))) }
    }
    private func corpus() -> SearchCorpus { SearchCorpus(people: all(Person.self), courseworkTasks: all(CourseworkTask.self), todos: all(Todo.self), transactions: all(MoneyTransaction.self),
                                                          habits: all(Habit.self), prompts: all(Prompt.self), perplexityLinks: all(PerplexityLink.self)) }
}
