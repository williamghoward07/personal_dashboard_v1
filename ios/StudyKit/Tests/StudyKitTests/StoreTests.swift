import Foundation
import Testing
@testable import StudyKit

/// A server made of dictionaries that can be switched off or told to refuse.
final class FakeRemote: StudyRemote, @unchecked Sendable {
    private let lock = NSLock()
    private var tables: [String: [JSONValue]] = [:]
    private var _writes: [RemoteWrite] = []
    var supabaseDown = false, siteDown = false
    var refuse: (@Sendable (RemoteWrite) -> StudyError?)?
    var beforeRows: (@Sendable (String) async -> Void)?

    var writes: [RemoteWrite] { lock.withLock { _writes } }
    func seed(_ table: String, _ rows: [JSONValue]) { lock.withLock { tables[table] = rows } }
    func table(_ name: String) -> [JSONValue] { lock.withLock { tables[name] ?? [] } }

    func rows(table: String, columns: String, orderedBy key: String) async throws -> [JSONValue] {
        if supabaseDown { throw StudyError.offline }
        let rows = self.table(table)
        await beforeRows?(table)
        return rows
    }
    func rpc(_ name: String, _ arguments: [String: JSONValue]) async throws -> JSONValue { .null }
    func site(_ request: SiteRequest) async throws -> JSONValue { if siteDown { throw StudyError.offline }; return ["path": .string(request.path)] }
    func upload(path: String, field: String, fileName: String, mimeType: String, data: Data, fields: [String: String]) async throws -> JSONValue { .null }
    func perform(_ write: RemoteWrite) async throws {
        switch write { case .site, .deleteTodo: if siteDown { throw StudyError.offline }; default: if supabaseDown { throw StudyError.offline } }
        if let error = refuse?(write) { throw error }
        lock.withLock {
            _writes.append(write)
            switch write {
            case .insert(let t, let rows, _, _): tables[t, default: []] += rows.filter { new in !(tables[t] ?? []).contains { $0["id"] == new["id"] } }
            case .update(let t, let key, let id, let f): tables[t] = tables[t]?.map { $0[key] == .string(id) ? .object(($0.object ?? [:]).merging(f) { $1 }) : $0 }
            case .delete(let t, let m): tables[t]?.removeAll { row in m.allSatisfy { row[$0.key] == .string($0.value) } }
            default: break
            }
        }
    }
}

@MainActor struct StoreTests {
    let remote = FakeRemote()
    func folder() -> URL { FileManager.default.temporaryDirectory.appending(path: "study-test-\(UUID().uuidString)") }
    func row(_ id: String, _ title: String) -> JSONValue { ["id": .string(id), "title": .string(title), "starred": false, "created_at": "2026-12-01T09:00:00+00:00"] }

    @Test func aWriteShowsAtOnceAndReachesTheServer() async {
        let store = StudyStore(remote: remote, storageDirectory: nil)
        let todo = store.insert(Todo(title: "Buy milk"), summary: "Add")
        #expect(store.rows(Todo.self).map(\.title) == ["Buy milk"] && !todo.createdAt.isEmpty && store.isPending(todo.id))
        await store.flush()
        #expect(store.pending.isEmpty && remote.table("todos").count == 1)
        // Only columns the live table has.
        #expect(remote.table("todos")[0]["mstodo_checklist_item_id"].isNull && remote.table("todos")[0].object?["mstodo_checklist_item_id"] == nil)
    }

    @Test func offlineChangesSurviveARestartAndAreSentInOrder() async {
        let dir = folder(); defer { try? FileManager.default.removeItem(at: dir) }
        remote.supabaseDown = true
        let first = StudyStore(remote: remote, storageDirectory: dir)
        let todo = first.insert(Todo(title: "Draft"), summary: "Add")
        first.update(Todo.self, todo.id, [.title: "Final", .dueDate: "2026-12-26"], summary: "Edit")
        await first.flush()
        #expect(first.sync == .offline && first.pending.count == 2)

        let second = StudyStore(remote: remote, storageDirectory: dir)
        #expect(second.row(Todo.self, todo.id)?.title == "Final" && second.pending.count == 2)
        remote.supabaseDown = false
        await second.refresh()
        #expect(second.sync == .idle && second.pending.isEmpty && second.lastSynced != nil)
        #expect(remote.table("todos").first?["title"] == "Final")
    }

    @Test func aRefreshKeepsUnsentChangesOnTop() async {
        remote.seed("todos", [row("a", "Old")])
        let store = StudyStore(remote: remote, storageDirectory: nil)
        await store.refresh()
        remote.refuse = { _ in .server(status: 503, message: "busy") }
        store.update(Todo.self, "a", [.title: "New"], summary: "Edit")
        await store.refresh()
        #expect(store.row(Todo.self, "a")?.title == "New" && store.pending.count == 1)
    }

    @Test func aChangeSentDuringARefreshIsNotLostToOlderRows() async {
        remote.seed("todos", [row("a", "Old")])
        let store = StudyStore(remote: remote, storageDirectory: nil)
        await store.refresh([Todo.self])
        remote.beforeRows = { _ in   // the rows are already read; now the user edits and the write lands first
            await store.update(Todo.self, "a", [.title: "New"], summary: "Edit"); await store.flush()
        }
        await store.refresh([Todo.self])
        #expect(remote.table("todos")[0]["title"] == "New")
        #expect(store.row(Todo.self, "a")?.title == "New")
    }

    @Test func aRefusedChangeIsUndoneAndKeptForTheUser() async {
        remote.seed("todos", [row("a", "Old")])
        let store = StudyStore(remote: remote, storageDirectory: nil)
        await store.refresh()
        remote.refuse = { _ in .server(status: 400, message: "Bad column") }
        store.update(Todo.self, "a", [.title: "New"], summary: "Rename")
        await store.flush()
        #expect(store.row(Todo.self, "a")?.title == "Old")
        #expect(store.refused.first?.error == "Bad column" && store.pending.isEmpty)
        remote.refuse = nil
        store.retry(store.refused[0]); await store.flush()
        #expect(remote.table("todos")[0]["title"] == "New" && store.refused.isEmpty)
    }

    @Test func theSiteBeingDownDoesNotHoldUpTheDatabase() async {
        let store = StudyStore(remote: remote, storageDirectory: nil)
        remote.siteDown = true
        store.enqueue(PendingWrite(summary: "Push", write: .site(path: "/api/microsoft/todo/push", body: ["todo_id": "a"]), bestEffort: true))
        store.insert(Todo(id: "b", title: "Other"), summary: "Add")
        await store.flush()
        #expect(remote.table("todos").count == 1 && store.pending.count == 1)
        remote.siteDown = false
        await store.flush()
        #expect(store.pending.isEmpty)
    }

    @Test func aRefusedChangeHoldsBackItsToDoPush() async {
        remote.seed("todos", [row("a", "Old")])
        let store = StudyStore(remote: remote, storageDirectory: nil)
        await store.refresh()
        remote.refuse = { if case .update = $0 { .server(status: 400, message: "No") } else { nil } }
        store.editTodo("a", [.title: "New"]); await store.flush()
        #expect(store.refused.count == 1 && store.pending.isEmpty && store.unmirrored.isEmpty)
        #expect(!remote.writes.contains { if case .site = $0 { true } else { false } })
        remote.refuse = nil
        store.retry(store.refused[0]); await store.flush()
        #expect(remote.writes.contains { if case .site = $0 { true } else { false } })
    }

    @Test func whatToDoRefusedIsRememberedAfterARestart() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: newID()); defer { try? FileManager.default.removeItem(at: folder) }
        let store = StudyStore(remote: remote, storageDirectory: folder)
        remote.refuse = { if case .site = $0 { .server(status: 404, message: "not_found") } else { nil } }
        let todo = try #require(store.addTodo("Call")); await store.flush()
        let again = StudyStore(remote: remote, storageDirectory: folder)
        #expect(again.unmirrored == [todo.id] && again.holdsTodoPull && again.mirrorWarning != nil)
        remote.refuse = nil
        again.retryTodoMirror(); await again.flush()
        #expect(!again.holdsTodoPull && again.mirrorWarning == nil)
    }

    @Test func anotherAccountNeverSeesOrSendsThisOnesData() async {
        let folder = FileManager.default.temporaryDirectory.appending(path: newID()); defer { try? FileManager.default.removeItem(at: folder) }
        let store = StudyStore(remote: remote, storageDirectory: folder)
        store.adopt(owner: "one"); remote.supabaseDown = true
        store.insert(Todo(id: "x", title: "Private"), summary: "Add"); await store.flush()
        let same = StudyStore(remote: remote, storageDirectory: folder); same.adopt(owner: "one")
        #expect(same.pending.count == 1)
        let other = StudyStore(remote: remote, storageDirectory: folder); other.adopt(owner: "two")
        #expect(other.pending.isEmpty && other.rows(Todo.self).isEmpty)
    }

    /// Closed between the two files: the queue is what counts, and the tables catch up with it.
    @Test func aChangeSavedOnlyInTheQueueShowsAndIsSentAfterAReopen() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: newID()); defer { try? FileManager.default.removeItem(at: folder) }
        remote.supabaseDown = true
        let store = StudyStore(remote: remote, storageDirectory: folder)
        store.insert(Todo(id: "x", title: "A"), summary: "Add"); store.update(Todo.self, "x", [.title: "B"], summary: "Rename"); await store.flush()
        try FileManager.default.removeItem(at: folder.appending(path: "table-todos.json"))
        let again = StudyStore(remote: remote, storageDirectory: folder)
        #expect(again.row(Todo.self, "x")?.title == "B"); #expect(again.pending.count == 2)
    }
    @Test func aChangeTheQueueCouldNotSaveIsNotLeftInATable() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: newID()); defer { try? FileManager.default.removeItem(at: folder) }
        remote.supabaseDown = true
        let store = StudyStore(remote: remote, storageDirectory: folder)
        try FileManager.default.createDirectory(at: folder.appending(path: "queue.json/full"), withIntermediateDirectories: true)   // nothing can be saved in its place
        store.insert(Todo(id: "x", title: "A"), summary: "Add"); await store.flush()
        #expect(store.storageProblem != nil)
        #expect(StudyStore(remote: remote, storageDirectory: folder).row(Todo.self, "x") == nil)
    }

    @Test func aQueueThatCannotBeSavedIsReported() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: newID()); defer { try? FileManager.default.removeItem(at: folder) }
        let store = StudyStore(remote: remote, storageDirectory: folder)
        try FileManager.default.removeItem(at: folder); try Data().write(to: folder)   // a file where the folder was
        store.insert(Todo(id: "x", title: "A"), summary: "Add")
        #expect(store.storageProblem != nil)
    }

    @Test func aRefusedMirrorOnlyWarns() async {
        let store = StudyStore(remote: remote, storageDirectory: nil)
        remote.refuse = { if case .site = $0 { .server(status: 404, message: "not_found") } else { nil } }
        store.enqueue(PendingWrite(summary: "Push", write: .site(path: "/x", body: .null), bestEffort: true))
        await store.flush()
        #expect(store.refused.isEmpty && store.mirrorWarning != nil)
    }

    @Test func eraseForgetsEverything() async {
        let dir = folder(); defer { try? FileManager.default.removeItem(at: dir) }
        remote.seed("todos", [row("a", "Old")])
        let store = StudyStore(remote: remote, storageDirectory: dir)
        await store.refresh(); _ = try? await store.fetch(SiteRequest(.get, "/api/x"), keepAs: "x")
        store.erase()
        let again = StudyStore(remote: remote, storageDirectory: dir)
        #expect(store.rows(Todo.self).isEmpty && again.rows(Todo.self).isEmpty && again.reply("x") == nil && again.isEmpty)
    }

    /// Every column a model reads exists in the live table, except the ones the live database is still missing.
    @Test func modelsMatchTheLiveSchema() throws {
        let url = try #require(Bundle.module.url(forResource: "schema", withExtension: "json", subdirectory: "Fixtures"))
        let schema = try JSONDecoder().decode([String: [String: JSONValue]].self, from: Data(contentsOf: url))
        let unapplied: Set = ["follow_ups.completed_at", "todos.mstodo_checklist_item_id", "transactions.starling_status"]
        func check<T: StudyRow>(_ type: T.Type) throws {
            let columns = try #require(schema[T.table], "\(T.table) is not live")
            for key in T.CodingKeys.allCases where !unapplied.contains("\(T.table).\(key.stringValue)") { #expect(columns[key.stringValue] != nil, "\(T.table).\(key.stringValue)") }
            let required = columns.filter { $0.value["nullable"] == false && $0.key != "user_id" }.keys
            let hidden = required.filter { name in !T.CodingKeys.allCases.contains { $0.stringValue == name } }
            #expect(hidden.isEmpty, "\(T.table) hides \(hidden)")
        }
        for type in allStudyRowTypes { try check(type) }
        #expect(allStudyRowTypes.count == Set(allStudyRowTypes.map { $0.table }).count)
    }
}

struct LiveRemoteTests {
    func remote(_ handler: @escaping ScriptedHTTP.Handler) -> (LiveRemote, ScriptedHTTP) {
        let http = ScriptedHTTP(handler)
        return (LiveRemote(auth: AuthClient(config: testConfig, http: http, storage: MemorySessionStorage(testSession())), http: http), http)
    }

    @Test func readsPastTheRowLimit() async throws {
        let (r, http) = remote { request in
            let offset = Int(URLComponents(url: request.url!, resolvingAgainstBaseURL: false)!.queryItems!.first { $0.name == "offset" }!.value!)!
            return (200, "[" + (0..<(offset == 0 ? 1000 : 3)).map { #"{"id":"\#(offset + $0)"}"# }.joined(separator: ",") + "]", [:])
        }
        #expect(try await r.rows(table: "transactions", columns: "*", orderedBy: "id").count == 1003)
        #expect(http.requests.count == 2 && http.requests[0].value(forHTTPHeaderField: "Authorization") == "Bearer access-1")
        #expect(http.requests[0].value(forHTTPHeaderField: "Cookie") == nil)
    }

    /// What an app does right after signing in. It failed, and then crashed, only when optimised: run it with `swift test -c release`.
    @MainActor @Test func aRefreshFillsEveryTableAndTheSiteAnswersAfterIt() async throws {
        let (r, _) = remote { request in
            let url = request.url!
            return (200, url.host() == "dashboard.example" ? #"{"days":[]}"# : #"[{"id":"\#(url.lastPathComponent)-1","title":"Invented"}]"#, [:])
        }
        let store = StudyStore(remote: r, storageDirectory: nil)
        for _ in 0..<3 {
            await store.refresh()
            let empty = allStudyRowTypes.filter { store.count($0) == 0 }.map { $0.table }
            #expect(empty == [UserSettingsRow.table])   // its key is user_id, which these rows don't have
            try await store.refreshTimetable()
        }
        #expect(store.reply("timetable") != nil)
    }

    @Test func aLoginRedirectMeansTheSiteRefusedTheSession() async {
        let (r, http) = remote { $0.url!.path().contains("token") ? (200, tokenReply, [:]) : (307, "", ["Location": "/login"]) }
        await #expect(throws: StudyError.siteRejectedSession) { _ = try await r.site(SiteRequest(.get, "/api/timetable")) }
        #expect(http.requests.count == 3)   // once, a refresh, once more
        #expect(http.requests[0].value(forHTTPHeaderField: "Cookie")?.hasPrefix("sb-abcdefghijklmnopqrst-auth-token=base64-") == true)
        #expect(http.requests[0].value(forHTTPHeaderField: "Authorization") == nil)
    }

    @Test func reconnectAndServerErrorsAreTold() async {
        let (google, _) = remote { _ in (409, #"{"error":"reconnect_required"}"#, [:]) }
        await #expect(throws: StudyError.reconnectNeeded("Google Calendar")) { _ = try await google.site(SiteRequest(.get, "/api/calendar/today")) }
        let (broken, _) = remote { _ in (502, #"{"error":"calendar_fetch_failed"}"#, [:]) }
        await #expect(throws: StudyError.server(status: 502, message: "The dashboard site couldn't do that (calendar fetch failed).")) { _ = try await broken.site(SiteRequest(.get, "/x")) }
    }

    @Test func aLinkedTodoIsKeptWhenToDoCannotDeleteIt() async throws {
        for linked in [true, false] {
            let (r, http) = remote { request in
                if request.url!.host() == "dashboard.example" { return (404, #"{"error":"not_found"}"#, [:]) }
                return (200, request.httpMethod == "GET" ? #"[{"mstodo_task_id":\#(linked ? #""t1""# : "null")}]"# : "", [:])
            }
            if linked { await #expect(throws: StudyError.self) { try await r.perform(.deleteTodo(id: "a")) } } else { try await r.perform(.deleteTodo(id: "a")) }
            #expect(http.requests.contains { $0.httpMethod == "DELETE" } == !linked)
        }
    }

    @Test func insertsAreSafeToRepeat() async throws {
        let (r, http) = remote { _ in (201, "", [:]) }
        try await r.perform(.insert(table: "todos", rows: [["id": "a"]], onConflict: "id", merge: false))
        #expect(http.requests[0].url?.query() == "on_conflict=id" && http.requests[0].value(forHTTPHeaderField: "Prefer") == "resolution=ignore-duplicates,return=minimal")
    }
}
