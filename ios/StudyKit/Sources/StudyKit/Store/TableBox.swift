import Foundation
import Observation

/// One table in memory: the raw rows, and the typed rows made from them. Reading `rows` in a view tracks this table only.
@MainActor
class AnyTableBox {
    var fetchedAt: Date?
    var raw: [String: JSONValue] { [:] }
    func replace(_ rows: [String: JSONValue]) {}
    func apply(_ effect: LocalEffect) {}
}

@MainActor @Observable
final class TableBox<Row: StudyRow>: AnyTableBox {
    private(set) var rows: [Row] = []
    @ObservationIgnored private var index: [String: Int] = [:]
    @ObservationIgnored private var stored: [String: JSONValue] = [:]
    override var raw: [String: JSONValue] { stored }

    override func replace(_ new: [String: JSONValue]) {
        guard new != stored else { return }
        stored = new
        // A row this version can't read is skipped rather than failing the table.
        let sorted = new.sorted { $0.key < $1.key }
        let all = try? JSONDecoder().decode([Row].self, from: JSONEncoder().encode(sorted.map(\.value)))
        rows = all ?? sorted.compactMap { try? $0.value.decode(Row.self) }
        reindex()
    }

    override func apply(_ effect: LocalEffect) {
        switch effect {
        case .put(_, let id, let row): set(id, row)
        case .patch(_, let id, let fields):
            guard var row = stored[id]?.object else { return }
            row.merge(fields) { $1 }
            set(id, .object(row))
        case .remove(_, let id):
            stored[id] = nil
            if let i = index[id] { rows.remove(at: i); reindex() }
        }
    }

    private func set(_ id: String, _ json: JSONValue) {
        guard let row = try? json.decode(Row.self) else { return }
        stored[id] = json
        if let i = index[id] { rows[i] = row } else { index[id] = rows.count; rows.append(row) }
    }
    private func reindex() { index = Dictionary(rows.enumerated().map { ($1.rowID, $0) }, uniquingKeysWith: { $1 }) }
}

/// What a write changes here before the server has answered.
public enum LocalEffect: Codable, Sendable, Hashable {
    case put(table: String, id: String, row: JSONValue)
    case patch(table: String, id: String, fields: [String: JSONValue])
    case remove(table: String, id: String)

    var table: String { switch self { case .put(let t, _, _), .patch(let t, _, _), .remove(let t, _): t } }
    var id: String { switch self { case .put(_, let i, _), .patch(_, let i, _), .remove(_, let i): i } }
}

/// A change made on this device that the server hasn't confirmed.
public struct PendingWrite: Codable, Sendable, Hashable, Identifiable {
    public var id = newID()
    public var createdAt = Instant.now()
    /// For the "needs attention" list, e.g. "Add “Buy milk”".
    public var summary: String
    public var write: RemoteWrite
    public var effects: [LocalEffect]
    /// Mirrors like the To Do push: a refusal is reported once and dropped, because the site retries on its own next pull.
    public var bestEffort: Bool
    public var error: String?
    /// On a refused change: the mirror push that was held back with it.
    var followers: [PendingWrite]?

    public init(summary: String, write: RemoteWrite, effects: [LocalEffect] = [], bestEffort: Bool = false) {
        self.summary = summary; self.write = write; self.effects = effects; self.bestEffort = bestEffort
    }
}

/// A site or RPC reply kept for offline use, e.g. a month of calendar events.
public struct StoredReply: Codable, Sendable, Hashable {
    public var value: JSONValue
    public var fetchedAt: Date
    public init(value: JSONValue, fetchedAt: Date) { self.value = value; self.fetchedAt = fetchedAt }
}
