import Foundation
import Observation

/// The app's data: every table in memory, cached on disk, changed here first and on the server as soon as possible.
///
/// Reads never wait for the network. Writes show at once, are saved to a queue that survives termination, and are sent in order.
@MainActor @Observable
public final class StudyStore {
    public enum SyncState: Sendable, Equatable { case idle, syncing, offline, signInNeeded, failed(String) }

    public private(set) var sync: SyncState = .idle
    /// When every table was last fetched together.
    public private(set) var lastSynced: Date?
    /// Changes waiting to be sent, oldest first.
    public private(set) var pending: [PendingWrite] = []
    /// Changes the server refused. They are no longer shown in the data; the user can retry or discard them.
    public private(set) var refused: [PendingWrite] = []
    /// The last thing a mirror like Microsoft To Do refused. The change itself is saved.
    public var mirrorWarning: String?
    /// Todos with a change Microsoft To Do refused. Kept across launches: while there are any, a pull would undo them.
    public private(set) var unmirrored: Set<String> = []
    /// Set when this device can't save the queue (a full disk): unsent changes would be lost if the app closed.
    public private(set) var storageProblem: String?
    /// Goes up when this app changes the Google calendar, so screens know to fetch again.
    public internal(set) var calendarVersion = 0

    @ObservationIgnored public let remote: any StudyRemote
    @ObservationIgnored private let files: CacheFiles
    @ObservationIgnored private var boxes: [String: AnyTableBox] = [:]
    @ObservationIgnored private let types: [String: any StudyRow.Type]
    private var replies: [String: StoredReply] = [:]
    @ObservationIgnored private var flushTask: Task<Void, Never>?
    /// Writes confirmed while a refresh was on its way: its rows may predate them.
    @ObservationIgnored private var justSent: [(at: Int, write: PendingWrite)] = []
    @ObservationIgnored private var clock = 0
    /// Clears on sign-out, so a slow reply for one account can't land in the next.
    @ObservationIgnored private var generation = 0

    public init(remote: any StudyRemote, storageDirectory: URL?) {
        self.remote = remote
        files = CacheFiles(directory: storageDirectory)
        types = Dictionary(allStudyRowTypes.map { ($0.table, $0) }, uniquingKeysWith: { $1 })
        for type in allStudyRowTypes { boxes[type.table] = Self.box(type) }
        load()
    }

    private static func box<T: StudyRow>(_ type: T.Type) -> AnyTableBox { TableBox<T>() }

    // MARK: Reading

    /// Every row of a table, in no particular order: sort for display.
    public func rows<T: StudyRow>(_ type: T.Type) -> [T] { (boxes[T.table] as? TableBox<T>)?.rows ?? [] }
    public func row<T: StudyRow>(_ type: T.Type, _ id: String?) -> T? { id.flatMap { id in rows(type).first { $0.rowID == id } } }
    public func count(_ type: any StudyRow.Type) -> Int { boxes[type.table]?.raw.count ?? 0 }
    /// Whether the live table has this column. Some migrations aren't applied, so ask before writing one that may be missing.
    func has(_ column: String, in table: String) -> Bool { boxes[table]?.raw.values.first?.object?.keys.contains(column) ?? false }

    public func reply(_ key: String) -> StoredReply? { replies[key] }

    /// True until the first successful sync on this device.
    public var isEmpty: Bool { lastSynced == nil }
    public func isPending(_ id: String) -> Bool { pending.contains { $0.effects.contains { $0.id == id } } }

    // MARK: Refreshing

    /// Sends what's waiting, then fetches the tables. Safe to call as often as you like.
    public func refresh(_ tables: [any StudyRow.Type] = allStudyRowTypes) async {
        guard sync != .syncing else { return }
        sync = .syncing
        await flush()
        let started = clock, round = generation, remote = remote
        var firstError: (any Error)?
        await withTaskGroup(of: (String, Result<[JSONValue], any Error>).self) { group in
            var queue = tables.map { (table: $0.table, columns: $0.columns, key: $0.primaryKey) }[...]
            func next() {
                guard let t = queue.popFirst() else { return }
                group.addTask {
                    // Keep `rows` on its own line. With the `await` inside the returned tuple, Swift 6.4.2 loses the table's name in optimised
                    // builds: every table came back empty and the app crashed soon after signing in. Only a Release build shows it.
                    do {
                        let rows = try await remote.rows(table: t.table, columns: t.columns, orderedBy: t.key)
                        return (t.table, .success(rows))
                    }
                    catch { return (t.table, .failure(error)) }
                }
            }
            for _ in 0..<6 { next() }
            for await (table, result) in group {
                switch result {
                case .success(let rows): if round == generation { merge(rows, into: table, since: started) }
                case .failure(let error): if !Self.isMissingTable(error) { firstError = firstError ?? error }
                }
                if firstError == nil || (firstError as? StudyError)?.isTransient == false { next() }   // no point asking 50 times while offline
            }
        }
        guard round == generation else { return }
        justSent.removeAll()
        if let firstError { sync = Self.state(for: firstError) } else {
            sync = .idle
            if tables.count == allStudyRowTypes.count { lastSynced = Date(); files.write(lastSynced, "synced") }
        }
    }

    private static func isMissingTable(_ error: any Error) -> Bool {
        if case .server(404, _) = error as? StudyError { return true }
        return false
    }

    static func state(for error: any Error) -> SyncState {
        switch error as? StudyError {
        case .offline: .offline
        case .signInNeeded: .signInNeeded
        default: error is CancellationError ? .idle : .failed(error.localizedDescription)
        }
    }

    private func merge(_ rows: [JSONValue], into table: String, since started: Int) {
        guard let box = boxes[table], let key = types[table]?.primaryKey else { return }
        var fresh = Dictionary(rows.compactMap { row in Self.text(row[key]).map { ($0, row) } }, uniquingKeysWith: { $1 })
        for write in justSent.filter({ $0.at > started }).map(\.write) + pending {
            for effect in write.effects where effect.table == table { Self.apply(effect, to: &fresh) }
        }
        box.replace(fresh)
        box.fetchedAt = Date()
        files.write(Array(fresh.values), "table-\(table)")
    }

    private static func text(_ v: JSONValue) -> String? { v.string ?? v.int.map(String.init) }
    private static func apply(_ effect: LocalEffect, to rows: inout [String: JSONValue]) {
        switch effect {
        case .put(_, let id, let row): rows[id] = .object((rows[id]?.object ?? [:]).merging(row.object ?? [:]) { $1 })
        case .patch(_, let id, let fields): if let row = rows[id]?.object { rows[id] = .object(row.merging(fields) { $1 }) }
        case .remove(_, let id): rows[id] = nil
        }
    }

    /// Fetches a site route and keeps the reply for offline use. Throws, and leaves the kept reply alone, when it can't be fetched.
    @discardableResult
    public func fetch(_ request: SiteRequest, keepAs key: String) async throws -> JSONValue {
        let round = generation
        let value = try await remote.site(request)
        if round == generation { keep(value, as: key) }
        return value
    }
    public func keep(_ value: JSONValue, as key: String) {
        replies[key] = StoredReply(value: value, fetchedAt: Date())
        // Old calendar months and one-off lookups shouldn't pile up.
        if replies.count > 60, let oldest = replies.min(by: { $0.value.fetchedAt < $1.value.fetchedAt })?.key { replies[oldest] = nil }
        files.write(replies, "replies")
    }

    // MARK: Writing

    /// Applies a change here at once and queues it for the server.
    public func enqueue(_ write: PendingWrite) {
        for effect in write.effects { boxes[effect.table]?.apply(effect) }
        pending.append(write)
        // The queue first: a table saved with a change that is not in the queue would pass for one the server has, and be lost at the next refresh.
        saveQueue()
        if storageProblem == nil { for table in Set(write.effects.map(\.table)) { saveTable(table) } }
        startFlush()
    }

    /// Adds a row. Returns it as stored.
    @discardableResult
    public func insert<T: StudyRow>(_ row: T, onConflict: String? = nil, merge: Bool = false, summary: String) -> T {
        guard var fields = (try? JSONValue(encoding: row))?.object else { return row }
        let now = Instant.now()
        for (key, value) in fields where value == "" && key.hasSuffix("_at") { fields[key] = .string(now) }
        let json = JSONValue.object(fields)
        enqueue(PendingWrite(summary: summary, write: .insert(table: T.table, rows: [json], onConflict: onConflict ?? T.primaryKey, merge: merge),
                             effects: [.put(table: T.table, id: row.rowID, row: json)]))
        return (try? json.decode(T.self)) ?? row
    }

    public func update<T: StudyRow>(_ type: T.Type, _ id: String, _ fields: [T.CodingKeys: JSONValue], summary: String) {
        guard !fields.isEmpty else { return }
        let named = Dictionary(uniqueKeysWithValues: fields.map { ($0.key.stringValue, $0.value) })
        enqueue(PendingWrite(summary: summary, write: .update(table: T.table, key: T.primaryKey, id: id, fields: named),
                             effects: [.patch(table: T.table, id: id, fields: named)]))
    }

    /// Deletes a row, and here everything the database deletes or clears with it. Give the result to `restore` to undo it.
    @discardableResult
    public func delete<T: StudyRow>(_ type: T.Type, _ id: String, summary: String) -> Deleted {
        let effects = removal(T.table, id), gone = snapshot(effects)
        enqueue(PendingWrite(summary: summary, write: .delete(table: T.table, match: [T.primaryKey: id]), effects: effects))
        return gone
    }

    /// Everything a delete took with it.
    public struct Deleted: Sendable {
        var rows: [(table: String, id: String, row: JSONValue)] = []
        var cleared: [(table: String, id: String, fields: [String: JSONValue])] = []
    }
    func snapshot(_ effects: [LocalEffect]) -> Deleted {
        var out = Deleted()
        for effect in effects {
            guard let row = boxes[effect.table]?.raw[effect.id] else { continue }
            switch effect {
            case .remove: out.rows.append((effect.table, effect.id, row))
            case .patch(_, _, let fields): out.cleared.append((effect.table, effect.id, fields.reduce(into: [:]) { $0[$1.key] = row[$1.key] }))
            case .put: break
            }
        }
        return out
    }
    /// Undoes a delete: the row, the rows that went with it, and the links to it that were cleared.
    public func restore(_ gone: Deleted, summary: String = "Undo delete") {
        for r in gone.rows {
            enqueue(PendingWrite(summary: summary, write: .insert(table: r.table, rows: [r.row], onConflict: types[r.table]?.primaryKey ?? "id", merge: false), effects: [.put(table: r.table, id: r.id, row: r.row)]))
        }
        for c in gone.cleared where boxes[c.table]?.raw[c.id] != nil {
            enqueue(PendingWrite(summary: summary, write: .update(table: c.table, key: types[c.table]?.primaryKey ?? "id", id: c.id, fields: c.fields), effects: [.patch(table: c.table, id: c.id, fields: c.fields)]))
        }
    }

    func removal(_ table: String, _ id: String) -> [LocalEffect] {
        [.remove(table: table, id: id)] + (Relations.children[table] ?? []).flatMap { child in
            (boxes[child.table]?.raw ?? [:]).filter { $0.value[child.column] == .string(id) && $0.key != id }.flatMap { row in
                child.cascades ? removal(child.table, row.key) : [.patch(table: child.table, id: row.key, fields: [child.column: .null])]
            }
        }
    }

    // MARK: Sending

    private func startFlush() {
        guard flushTask == nil else { return }
        flushTask = Task { await self.drain(); self.flushTask = nil }
    }

    /// Sends queued changes now and waits for the outcome.
    public func flush() async {
        startFlush()
        await flushTask?.value
    }

    private func drain() async {
        var blocked: Set<String> = []   // rows whose earlier change is still waiting
        var skipped: Set<String> = []
        while let next = pending.first(where: { !skipped.contains($0.id) }) {
            let ids = Set(next.effects.map(\.id) + Self.subject(of: next.write))
            if !blocked.isDisjoint(with: ids) { skipped.insert(next.id); continue }
            let round = generation
            do {
                try await remote.perform(next.write)
                guard round == generation else { return }
                clock += 1
                if sync == .syncing || !next.effects.isEmpty { justSent.append((clock, next)) }
                if justSent.count > 200 { justSent.removeFirst() }
                remove(next)
                if sync == .offline || sync == .signInNeeded { sync = .idle }
            } catch {
                guard round == generation else { return }
                if error is CancellationError { return }
                let known = error as? StudyError
                if known?.isTransient ?? false {
                    // The site can be down while Supabase works, so only a site call's own rows wait for it.
                    if Self.usesSite(next.write), await supabaseAnswers(after: known) {
                        guard round == generation else { return }
                        skipped.insert(next.id); blocked.formUnion(ids); continue
                    }
                    if sync != .syncing { sync = Self.state(for: error) }
                    return
                }
                if next.bestEffort {
                    if let message = Self.mirrorMessage(known) { mirrorWarning = message; unmirrored.formUnion(Self.subject(of: next.write)) }
                    remove(next)
                } else {
                    var failed = next; failed.error = error.localizedDescription
                    // The mirror push queued with this change must not go out without it.
                    if let i = pending.firstIndex(where: { $0.id == next.id }), pending.indices.contains(i + 1), pending[i + 1].bestEffort, !ids.isDisjoint(with: Self.subject(of: pending[i + 1].write)) {
                        failed.followers = [pending[i + 1]]; pending.remove(at: i + 1)
                    }
                    refused.append(failed)
                    remove(next)   // saves both lists together, so stopping here can't lose it
                    if case .insert = next.write { for case .put(let table, let id, _) in next.effects { boxes[table]?.apply(.remove(table: table, id: id)); saveTable(table) } }
                    await reload(Set(next.effects.map(\.table)))
                }
            }
        }
    }

    private func remove(_ write: PendingWrite) { pending.removeAll { $0.id == write.id }; saveQueue() }
    private static func usesSite(_ w: RemoteWrite) -> Bool { switch w { case .site, .deleteTodo: true; default: false } }
    private static func subject(of w: RemoteWrite) -> [String] {
        switch w { case .site(_, let body): [body["todo_id"].string].compactMap { $0 }; case .deleteTodo(let id): [id]; default: [] }
    }
    private func supabaseAnswers(after error: StudyError?) async -> Bool {
        guard error == .offline else { return error != .signInNeeded }
        return (try? await remote.rows(table: UserSettingsRow.table, columns: "user_id", orderedBy: "user_id")) != nil
    }
    /// Without a Microsoft connection the app simply works on its own; anything else is worth a line.
    private static func mirrorMessage(_ error: StudyError?) -> String? {
        if case .reconnectNeeded = error { return nil }
        return "Saved here, but not in Microsoft To Do: \(error?.localizedDescription ?? "the sync failed.")"
    }

    private func reload(_ tables: Set<String>) async {
        let round = generation
        for type in tables.compactMap({ types[$0] }) {
            let started = clock
            guard let rows = try? await remote.rows(table: type.table, columns: type.columns, orderedBy: type.primaryKey), round == generation else { continue }
            merge(rows, into: type.table, since: started)
        }
    }

    public func retry(_ write: PendingWrite) {
        refused.removeAll { $0.id == write.id }
        var again = write; again.error = nil; again.followers = nil
        enqueue(again)
        write.followers?.forEach(enqueue)
    }
    public func discard(_ write: PendingWrite) {
        refused.removeAll { $0.id == write.id }; saveQueue()
        Task { await reload(Set(write.effects.map(\.table))) }   // in case the first reload failed
    }
    /// Takes back the todos To Do refused, to send them again as they are now or to let To Do win.
    func takeUnmirrored() -> Set<String> { defer { unmirrored = []; mirrorWarning = nil; saveQueue() }; return unmirrored }

    // MARK: Disk

    /// Everything that exists nowhere else, saved as one file so the parts always agree.
    private struct Queue: Codable, Sendable { var pending: [PendingWrite] = [], refused: [PendingWrite] = [], unmirrored: Set<String> = [], owner: String? }
    @ObservationIgnored private var owner: String?
    private func saveQueue() {
        let saved = files.writeNow(Queue(pending: pending, refused: refused, unmirrored: unmirrored, owner: owner), "queue")
        let problem = saved ? nil : "This phone couldn't save your latest changes, probably because it's full. Keep the app open until they're sent."
        if storageProblem != problem { storageProblem = problem }
    }
    /// Says whose data this is. Someone else's cache and unsent changes are erased, never shown or sent.
    public func adopt(owner id: String) {
        guard owner != id else { return }
        if owner != nil { erase() }
        owner = id; saveQueue()
    }

    private func saveTable(_ table: String) { if let box = boxes[table] { files.write(Array(box.raw.values), "table-\(table)") } }

    private func load() {
        for (table, type) in types {
            guard let rows: [JSONValue] = files.read("table-\(table)") else { continue }
            boxes[table]?.replace(Dictionary(rows.compactMap { row in Self.text(row[type.primaryKey]).map { ($0, row) } }, uniquingKeysWith: { $1 }))
        }
        let queue: Queue = files.read("queue") ?? Queue()
        pending = queue.pending; refused = queue.refused; unmirrored = queue.unmirrored; owner = queue.owner
        // The app may have been closed after the queue was saved and before the tables were.
        for effect in pending.flatMap(\.effects) { boxes[effect.table]?.apply(effect) }
        if !unmirrored.isEmpty { mirrorWarning = "Saved here, but not in Microsoft To Do." }
        replies = files.read("replies") ?? [:]
        lastSynced = files.read("synced")
    }

    /// Forgets everything on this device, queued changes included.
    public func erase() {
        generation += 1
        flushTask?.cancel(); flushTask = nil
        pending = []; refused = []; replies = [:]; lastSynced = nil; justSent = []; mirrorWarning = nil; unmirrored = []; owner = nil; sync = .idle
        for box in boxes.values { box.replace([:]); box.fetchedAt = nil }
        files.eraseAll()
    }
}

/// Small JSON files, written off the main thread in order, readable once the phone has been unlocked after a restart.
final class CacheFiles: Sendable {
    let directory: URL?
    private let queue = DispatchQueue(label: "study.cache", qos: .utility)

    init(directory: URL?) {
        self.directory = directory
        guard var directory else { return }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var values = URLResourceValues(); values.isExcludedFromBackup = true
        try? directory.setResourceValues(values)
    }

    func write(_ value: some Encodable & Sendable, _ name: String) {
        guard let url = directory?.appending(path: "\(name).json") else { return }
        let work: @Sendable () -> Void = {
            guard let data = try? JSONEncoder().encode(value) else { return }
            #if os(iOS)
            try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            #else
            try? data.write(to: url, options: .atomic)
            #endif
        }
        queue.async(execute: work)
    }
    /// For unsent changes: on disk before the user can leave the app, and false if they couldn't be saved.
    func writeNow(_ value: some Encodable & Sendable, _ name: String) -> Bool {
        guard let url = directory?.appending(path: "\(name).json") else { return true }
        return queue.sync {
            guard let data = try? JSONEncoder().encode(value) else { return false }
            #if os(iOS)
            return (try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])) != nil
            #else
            return (try? data.write(to: url, options: .atomic)) != nil
            #endif
        }
    }

    func read<T: Decodable>(_ name: String) -> T? {
        guard let url = directory?.appending(path: "\(name).json") else { return nil }
        return queue.sync { (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(T.self, from: $0) } }
    }

    func eraseAll() {
        guard let directory else { return }
        queue.sync {
            for file in (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? [] where file.pathExtension == "json" {
                try? FileManager.default.removeItem(at: file)
            }
        }
    }
}
