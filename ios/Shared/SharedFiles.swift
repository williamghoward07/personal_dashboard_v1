import Foundation

/// The App Group folder the app, the widget and the share sheet all see. No sign-in or token is ever put here.
enum SharedFiles {
    static let group = "group.com.williamghoward07.studycopilot"
    static var folder: URL? { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) }

    static func write(_ value: some Encodable, to url: URL?) throws {
        guard let url else { throw CocoaError(.fileNoSuchFile) }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}

/// Something kept to sort out later, or shared from another app and waiting for this one to file it.
struct InboxNote: Codable, Hashable, Identifiable, Sendable {
    enum Destination: Codable, Hashable, Sendable { case inbox, todo, workspace(String) }
    var id = UUID().uuidString.lowercased()
    var text: String
    var url: String?
    var destination = Destination.inbox
    var createdAt = Date()

    static var folder: URL? { SharedFiles.folder?.appending(path: "inbox") }
    private var file: URL? { Self.folder?.appending(path: "\(id).json") }

    static func all() -> [InboxNote] {
        guard let folder, let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { return [] }
        return files.compactMap { try? JSONDecoder().decode(InboxNote.self, from: Data(contentsOf: $0)) }.sorted { $0.createdAt > $1.createdAt }
    }
    func save() throws { try SharedFiles.write(self, to: file) }
    func remove() { if let file { try? FileManager.default.removeItem(at: file) } }
}

/// What the widget and the share sheet need to know, written by the app after each sync.
struct TodaySnapshot: Codable, Hashable, Sendable {
    struct Session: Codable, Hashable, Sendable, Identifiable {
        var uid: String, name: String, type: String, room: String?, start: Date, end: Date, prep: String?
        var id: String { uid }
    }
    struct Place: Codable, Hashable, Sendable, Identifiable { var id: String, title: String }
    var writtenAt: Date
    /// From today on, soonest first.
    var sessions: [Session]
    /// Open todos with a due date, soonest first ("yyyy-MM-dd").
    var todos: [Todo]
    struct Todo: Codable, Hashable, Sendable { var title: String, due: String }
    var workspaces: [Place]

    static var file: URL? { SharedFiles.folder?.appending(path: "today.json") }
    static func load() -> TodaySnapshot? { file.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(TodaySnapshot.self, from: $0) } }
    func save() { try? SharedFiles.write(self, to: Self.file) }
    static func erase() { if let file { try? FileManager.default.removeItem(at: file) } }
}
