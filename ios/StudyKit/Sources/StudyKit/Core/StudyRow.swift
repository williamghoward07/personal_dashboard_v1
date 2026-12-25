import Foundation

/// One row of a live Supabase table.
public protocol StudyRow: Codable, Sendable, Hashable, Identifiable where ID: Sendable {
    /// Column names, so updates are written as `[.dueDate: ...]`.
    associatedtype CodingKeys: CodingKey, Hashable, CaseIterable, Sendable
    static var table: String { get }
    /// PostgREST `select`; `*` unless the table holds something the phone should not fetch.
    static var columns: String { get }
    static var primaryKey: String { get }
    var rowID: String { get }
}

extension StudyRow {
    public static var columns: String { "*" }
    public static var primaryKey: String { "id" }
}
extension StudyRow where ID == String {
    public var rowID: String { id }
}

/// A new row id, lower case as Postgres writes them. Made on the device so a retried insert can't duplicate.
public func newID() -> String { UUID().uuidString.lowercased() }
