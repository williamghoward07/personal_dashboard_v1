import Foundation

/// Lecture prep, Blackboard work and coursework.
extension StudyStore {
    // MARK: Lecture sessions

    /// What identifies a timetable session (or a Google event tracked as one, uid "gcal:<id>").
    public struct SessionRef: Sendable, Hashable {
        public var uid: String, moduleCode: String?, title: String, start: String?
        public init(uid: String, moduleCode: String?, title: String, start: String?) { self.uid = uid; self.moduleCode = moduleCode; self.title = title; self.start = start }
    }

    private func saveSession(_ s: SessionRef, _ fields: [LectureSession.CodingKeys: JSONValue], summary: String) {
        let id = rows(LectureSession.self).first { $0.uid == s.uid }?.id
        var named = Dictionary(uniqueKeysWithValues: fields.map { ($0.key.stringValue, $0.value) })
        named.merge(["uid": .string(s.uid), "module_code": JSONValue(s.moduleCode), "title": .string(s.title), "starts_at": JSONValue(s.start)]) { a, _ in a }
        // Keyed by uid, not id: another device may have made the row first. The local id is a stand-in until the next refresh.
        let localID = id ?? newID()
        var row = named; row["id"] = .string(localID)
        let effect: LocalEffect = id == nil ? .put(table: LectureSession.table, id: localID, row: .object(row)) : .patch(table: LectureSession.table, id: localID, fields: named)
        enqueue(PendingWrite(summary: summary, write: .insert(table: LectureSession.table, rows: [.object(named)], onConflict: "user_id,uid", merge: true), effects: [effect]))
    }

    /// Prep goes green only through this (Mark as done), never from ticks.
    public func setPrepDone(_ s: SessionRef, _ done: Bool) {
        saveSession(s, done ? [.prepDoneAt: .string(Instant.now())] : [.prepDoneAt: .null, .noReadings: false], summary: "\(done ? "Hand in" : "Reopen") prep for \(s.title)")
    }
    public func setFollowUpDone(_ s: SessionRef, _ done: Bool) { saveSession(s, [.notesDoneAt: done ? .string(Instant.now()) : .null], summary: "Follow-up for \(s.title)") }
    public func setSessionNote(_ s: SessionRef, _ note: String?) { saveSession(s, [.note: JSONValue(note.nonBlank)], summary: "Note for \(s.title)") }
    public func setTracked(_ s: SessionRef, _ tracked: Bool) { saveSession(s, [.tracked: .bool(tracked)], summary: "\(tracked ? "Track" : "Stop tracking") \(s.title)") }

    /// A task before the session ("prep") or a concept to review after it ("post"). A link makes it a reading.
    @discardableResult
    public func addSessionTask(_ uid: String, phase: String, title: String, url: String? = nil) -> SessionTask? {
        let link = url.nonBlank.flatMap(LinkLogic.normalize)
        if url.nonBlank != nil, link == nil { return nil }
        let title = title.trimmed.isEmpty ? link.map(LinkLogic.domainOf) ?? "" : title.trimmed
        guard !title.isEmpty else { return nil }
        return insert(SessionTask(phase: phase, position: rows(SessionTask.self).filter { $0.sessionUid == uid }.count, sessionUid: uid, title: title, url: link), summary: "Add “\(title)”")
    }
    public func setSessionTaskDone(_ t: SessionTask, _ done: Bool) { update(SessionTask.self, t.id, [.doneAt: done ? .string(Instant.now()) : .null], summary: "Tick “\(t.title)”") }

    /// A reading for a module's session, kept in that module's workspace (made if there isn't one).
    @discardableResult
    public func addSessionReading(_ s: SessionRef, moduleName: String, url: String, title: String? = nil) -> WorkspaceLink? {
        guard let code = s.moduleCode, LinkLogic.normalize(url) != nil else { return nil }
        return addLink(url, to: ensureModuleWorkspace(code, name: moduleName).id, title: title, sessionUid: s.uid)
    }

    @discardableResult
    public func ensureModuleWorkspace(_ code: String, name: String) -> Workspace {
        if let existing = rows(Workspace.self).first(where: { $0.moduleCode == code }) { return existing }
        return insert(Workspace(collapsedSections: [], hiddenSections: ["stats", "readings", "log", "time"], moduleCode: code, subtitle: code, title: name), summary: "Add module workspace \(code)")
    }

    // MARK: Blackboard (this app's own marks only; nothing is ever sent to Blackboard)

    public func confirmKeyDate(_ id: String) { setKeyDate(id, [.status: "confirmed"], "Confirm date") }
    public func dismissKeyDate(_ id: String) { setKeyDate(id, [.status: "dismissed"], "Dismiss date") }
    public func setKeyDateDone(_ id: String, _ done: Bool) { setKeyDate(id, [.doneAt: done ? .string(Instant.now()) : .null], done ? "Finish work" : "Reopen work") }
    /// Correcting a date confirms it. A stored time keeps its London wall-clock time on the new day.
    public func editKeyDate(_ id: String, dueOn day: String, title: String? = nil, category: String? = nil) {
        guard let date = row(BbKeyDate.self, id), LondonDay.isKey(day) else { return }
        let time = Instant.parse(date.dueAt).map(LondonDay.time)
        var fields: [BbKeyDate.CodingKeys: JSONValue] = [.dueOn: .string(day), .status: "confirmed", .dueAt: JSONValue(time.flatMap { LondonDay.date(day, $0) }.map(Instant.string))]
        if let title = title.nonBlank { fields[.title] = .string(title) }
        if let category { fields[.category] = .string(category) }
        setKeyDate(id, fields, "Correct date")
    }
    private func setKeyDate(_ id: String, _ fields: [BbKeyDate.CodingKeys: JSONValue], _ summary: String) {
        update(BbKeyDate.self, id, fields.merging([.updatedAt: .string(Instant.now())]) { a, _ in a }, summary: summary)
    }
    public func setAssignmentDone(_ id: String, _ done: Bool) { update(BbAssignment.self, id, [.doneAt: done ? .string(Instant.now()) : .null], summary: done ? "Finish assignment" : "Reopen assignment") }
    public func markAnnouncementRead(_ id: String) {
        guard row(BbAnnouncement.self, id)?.readAt == nil else { return }
        update(BbAnnouncement.self, id, [.readAt: .string(Instant.now())], summary: "Read announcement")
    }
    /// "hide" a Blackboard item on one session, "attach" it, or nil to go back to automatic matching.
    public func setSessionOverride(_ uid: String, content: String, action: String?) {
        let existing = rows(BbSessionOverride.self).filter { $0.sessionUid == uid && $0.contentId == content }
        guard let action else {
            return enqueue(PendingWrite(summary: "Restore item", write: .delete(table: BbSessionOverride.table, match: ["session_uid": uid, "content_id": content]),
                                        effects: existing.map { .remove(table: BbSessionOverride.table, id: $0.id) }))
        }
        if let old = existing.first { return update(BbSessionOverride.self, old.id, [.action: .string(action)], summary: "Change item") }
        insert(BbSessionOverride(action: action, contentId: content, sessionUid: uid), onConflict: "user_id,session_uid,content_id", merge: true, summary: action == "hide" ? "Hide item" : "Attach item")
    }

    // MARK: Coursework (`tasks`) and captured study tasks (`education_tasks`), which stay separate tables

    public func setEducationTaskDone(_ t: EducationTask, _ done: Bool) { update(EducationTask.self, t.id, [.completedAt: done ? .string(Instant.now()) : .null], summary: "\(done ? "Finish" : "Reopen") “\(t.title)”") }
    public func setCourseworkStatus(_ t: CourseworkTask, _ status: String) { update(CourseworkTask.self, t.id, [.status: .string(status)], summary: "\(t.title ?? "Task"): \(status)") }
    @discardableResult
    public func logTaskTime(_ taskId: String, minutes: Int, day: String) -> TaskTimeLog { insert(TaskTimeLog(date: day, minutesSpent: minutes, taskId: taskId), summary: "Log \(minutes) min") }
}
