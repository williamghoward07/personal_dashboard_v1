import Foundation

extension StudyStore {
    @discardableResult
    public func addWorkspace(_ title: String, folderId: String? = nil) -> Workspace? {
        guard !title.trimmed.isEmpty else { return nil }
        return insert(Workspace(collapsedSections: [], folderId: folderId, hiddenSections: ["readings", "time"], title: title.trimmed), summary: "Add workspace “\(title)”")
    }
    public func setWorkspaceArchived(_ w: Workspace, _ archived: Bool) { update(Workspace.self, w.id, [.archivedAt: archived ? .string(Instant.now()) : .null], summary: "\(archived ? "Archive" : "Restore") “\(w.title)”") }
    /// Drives "opened 2 days ago" and the recent order.
    public func noteWorkspaceOpened(_ id: String) { insert(WorkspaceVisit(startedAt: Instant.now(), workspaceId: id), summary: "Open workspace") }

    @discardableResult
    public func addWorkspaceFolder(_ name: String, parentId: String? = nil, color: String? = nil) -> WorkspaceFolder? {
        guard !name.trimmed.isEmpty else { return nil }
        let siblings = rows(WorkspaceFolder.self).filter { $0.parentId == parentId }
        return insert(WorkspaceFolder(color: color, name: name.trimmed, parentId: parentId, sortOrder: nextOrder(siblings.map(\.sortOrder))), summary: "Add folder “\(name)”")
    }
    /// The database moves a deleted folder's contents up a level.
    public func deleteWorkspaceFolder(_ folder: WorkspaceFolder) {
        let up = JSONValue(folder.parentId)
        enqueue(PendingWrite(summary: "Delete folder “\(folder.name)”", write: .delete(table: WorkspaceFolder.table, match: ["id": folder.id]),
                             effects: rows(WorkspaceFolder.self).filter { $0.parentId == folder.id }.map { .patch(table: WorkspaceFolder.table, id: $0.id, fields: ["parent_id": up]) }
                                 + rows(Workspace.self).filter { $0.folderId == folder.id }.map { .patch(table: Workspace.table, id: $0.id, fields: ["folder_id": up]) }
                                 + [.remove(table: WorkspaceFolder.table, id: folder.id)]))
    }

    /// Adds a source, or with a week or session a reading. Nil when the text isn't a link.
    @discardableResult
    public func addLink(_ url: String, to workspaceId: String, id: String = newID(), title: String? = nil, week: Int? = nil, sessionUid: String? = nil) -> WorkspaceLink? {
        guard let url = LinkLogic.normalize(url) else { return nil }
        let count = rows(WorkspaceLink.self).filter { $0.workspaceId == workspaceId }.count
        return insert(WorkspaceLink(id: id, isReading: sessionUid != nil, kind: WorkspaceLogic.detectLinkKind(url), position: count, sessionUid: sessionUid,
                                    title: title.nonBlank ?? LinkLogic.domainOf(url), url: url, week: week, workspaceId: workspaceId), summary: "Save \(LinkLogic.domainOf(url))")
    }
    public func setLinkDone(_ link: WorkspaceLink, _ done: Bool) { update(WorkspaceLink.self, link.id, [.completedAt: done ? .string(Instant.now()) : .null], summary: "\(done ? "Finish" : "Reopen") “\(link.title)”") }

    /// The thinking log is append-only: an entry can't be edited or deleted.
    @discardableResult
    public func addWorkspaceNote(_ body: String, to workspaceId: String, kind: String = "note", footnote: String? = nil, tags: [String] = []) -> WorkspaceNote? {
        guard !body.trimmed.isEmpty else { return nil }
        return insert(WorkspaceNote(body: body.trimmed, footnote: footnote.nonBlank, kind: kind,
                                    tags: WorkspaceLogic.mergeTags(tags, WorkspaceLogic.extractHashtags(body)), workspaceId: workspaceId), summary: "Add note")
    }
    @discardableResult
    public func logStudyTime(_ minutes: Int, to workspaceId: String, day: String = LondonDay.key(), note: String? = nil) -> WorkspaceTimeLog? {
        guard (1...1440).contains(minutes) else { return nil }
        return insert(WorkspaceTimeLog(day: day, minutes: minutes, note: note.nonBlank, workspaceId: workspaceId), summary: "Log \(minutes) min")
    }
    public func linkTodo(_ todoId: String, toSource linkId: String) {
        guard !rows(WorkspaceLinkTodo.self).contains(where: { $0.todoId == todoId && $0.workspaceLinkId == linkId }) else { return }
        insert(WorkspaceLinkTodo(todoId: todoId, workspaceLinkId: linkId), onConflict: "workspace_link_id,todo_id", summary: "Link todo")
    }
}

/// The focus timer. It runs on the server's clock, so it needs a connection and is never queued.
public struct TimerSession: Codable, Sendable, Hashable {
    public var sessionGroupId: String, workspaceId: String, workspaceTitle: String?, label: String?, note: String?
    /// "running", "paused", "stopped" or "discarded".
    public var state: String
    public var startedAt: String?, endedAt: String?, runningSeconds: Int, checkinDue: Bool
    enum CodingKeys: String, CodingKey {
        case sessionGroupId = "session_group_id", workspaceId = "workspace_id", workspaceTitle = "workspace_title", label, note, state
        case startedAt = "started_at", endedAt = "ended_at", runningSeconds = "running_seconds", checkinDue = "checkin_due"
    }
    public init(sessionGroupId: String, workspaceId: String, workspaceTitle: String?, label: String? = nil, note: String? = nil, state: String,
                startedAt: String?, endedAt: String? = nil, runningSeconds: Int, checkinDue: Bool = false) {
        self.sessionGroupId = sessionGroupId; self.workspaceId = workspaceId; self.workspaceTitle = workspaceTitle; self.label = label; self.note = note
        self.state = state; self.startedAt = startedAt; self.endedAt = endedAt; self.runningSeconds = runningSeconds; self.checkinDue = checkinDue
    }
}
public struct TimeTotals: Codable, Sendable, Hashable {
    public var total: Int, timer: Int, manual: Int
    public init(total: Int, timer: Int, manual: Int) { self.total = total; self.timer = timer; self.manual = manual }
}

extension StudyStore {
    /// The open session, if any. The reply is kept, so the last known timer shows offline (`fetchedAt` says how old it is).
    @discardableResult
    public func refreshTimer() async throws -> TimerSession? {
        let reply = try await remote.rpc("timer_active", [:])
        keep(reply, as: "timer")
        return openTimer
    }
    public var openTimer: TimerSession? { try? reply("timer")?.value["session"].decode(TimerSession.self) }
    public var timerFetchedAt: Date? { reply("timer")?.fetchedAt }

    /// Starts a session. If another is open nothing starts and that one is returned with `conflict` true: offer `switchTimer`.
    public func startTimer(_ workspaceId: String, label: String? = nil) async throws -> (session: TimerSession?, conflict: Bool) {
        let reply = try await timer("timer_start", ["p_workspace_id": .string(workspaceId), "p_label": JSONValue(label.nonBlank), "p_client": "phone"])
        return (openTimer, reply["conflict"].bool ?? false)
    }
    public func switchTimer(_ workspaceId: String, label: String? = nil) async throws { try await timer("timer_switch", ["p_workspace_id": .string(workspaceId), "p_label": JSONValue(label.nonBlank), "p_client": "phone"]) }
    public func pauseTimer() async throws { try await timer("timer_pause", [:]) }
    public func resumeTimer() async throws { try await timer("timer_resume", ["p_client": "phone"]) }
    /// `trimTo`: "I actually stopped then". It must fall inside the last running stretch.
    public func stopTimer(trimTo: Date? = nil, note: String? = nil) async throws { try await timer("timer_stop", ["p_trim_to": JSONValue(trimTo.map(Instant.string)), "p_note": JSONValue(note.nonBlank)]) }
    public func discardTimer() async throws { try await timer("timer_discard", [:]) }
    public func acknowledgeTimer() async throws { try await timer("timer_checkin", [:]) }

    @discardableResult
    private func timer(_ name: String, _ arguments: [String: JSONValue]) async throws -> JSONValue {
        let reply: JSONValue
        do { reply = try await remote.rpc(name, arguments) } catch StudyError.server(let status, let message) {
            let plain = ["no_open_session": "No timer is running.", "not_running": "The timer is already paused.", "not_paused": "The timer is already running.",
                         "invalid_trim": "Pick a time between the start and now.", "workspace_not_found": "That workspace no longer exists."]
            _ = try? await refreshTimer()
            throw StudyError.server(status: status, message: plain[message] ?? message)
        }
        _ = try? await refreshTimer()
        await refresh([TimerSegment.self])
        return reply
    }

    /// Timer and manual time together, in seconds, for London days `from`...`to`.
    public func timeTotals(from: String, to: String, workspaceId: String? = nil) async throws -> TimeTotals {
        try await remote.rpc("time_breakdown", ["p_from": .string(from), "p_to": .string(to), "p_workspace_id": JSONValue(workspaceId)]).decode(TimeTotals.self)
    }
}
