import Foundation

/// One change to send. Codable, because it can wait in the queue across launches.
public enum RemoteWrite: Codable, Sendable, Hashable {
    /// `merge` updates an existing row with the same conflict key; otherwise an existing row is left alone, which makes a repeated insert harmless.
    case insert(table: String, rows: [JSONValue], onConflict: String, merge: Bool)
    case update(table: String, key: String, id: String, fields: [String: JSONValue])
    case delete(table: String, match: [String: String])
    case rpc(name: String, arguments: [String: JSONValue])
    /// A POST to one of the site's API routes.
    case site(path: String, body: JSONValue)
    /// A todo leaves Microsoft To Do before it leaves the database, or the next pull would bring it back.
    case deleteTodo(id: String)
}

public struct SiteRequest: Sendable, Hashable {
    public enum Method: String, Sendable { case get = "GET", post = "POST", delete = "DELETE" }
    public var method: Method, path: String, query: [String: String], body: JSONValue?
    /// AI routes think for a while.
    public var timeout: TimeInterval
    public init(_ method: Method = .get, _ path: String, query: [String: String] = [:], body: JSONValue? = nil, timeout: TimeInterval = 25) {
        self.method = method; self.path = path; self.query = query; self.body = body; self.timeout = timeout
    }
}

/// Everything the kit asks of the outside world. `LiveRemote` is the real thing, `DemoRemote` an in-memory stand-in.
public protocol StudyRemote: Sendable {
    func rows(table: String, columns: String, orderedBy key: String) async throws -> [JSONValue]
    func rpc(_ name: String, _ arguments: [String: JSONValue]) async throws -> JSONValue
    func site(_ request: SiteRequest) async throws -> JSONValue
    /// Posts a file to a site route as multipart form data.
    func upload(path: String, field: String, fileName: String, mimeType: String, data: Data, fields: [String: String]) async throws -> JSONValue
    func perform(_ write: RemoteWrite) async throws
}

public struct LiveRemote: StudyRemote {
    let auth: AuthClient, http: any HTTPTransport, config: StudyConfig
    static let pageSize = 1000   // PostgREST's row limit on this project

    public init(auth: AuthClient, http: any HTTPTransport = URLSessionTransport()) { self.auth = auth; self.http = http; config = auth.config }

    // MARK: Supabase

    private func rest(_ method: String, _ path: String, query: [URLQueryItem] = [], body: JSONValue? = nil, prefer: String? = nil) async throws -> JSONValue {
        var url = URLComponents(url: config.supabaseURL.appending(path: "rest/v1/\(path)"), resolvingAgainstBaseURL: false)!
        if !query.isEmpty {
            url.queryItems = query
            url.percentEncodedQuery = url.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")   // a literal plus would arrive as a space
        }
        for attempt in 0...1 {
            let session = try await auth.validSession(forceRefresh: attempt == 1)
            var request = URLRequest(method, url.url!, json: body)
            request.setValue(config.publishableKey, forHTTPHeaderField: "apikey")
            request.setValue("Bearer \(session.accessToken)", forHTTPHeaderField: "Authorization")
            if let prefer { request.setValue(prefer, forHTTPHeaderField: "Prefer") }
            let (data, response) = try await http.send(request)
            if (200..<300).contains(response.statusCode) { return Reply.json(data) }
            if response.statusCode == 401, attempt == 0 { continue }
            throw response.statusCode == 401 ? StudyError.signInNeeded : Reply.failure(data, response.statusCode)
        }
        throw StudyError.signInNeeded
    }

    public func rows(table: String, columns: String, orderedBy key: String) async throws -> [JSONValue] {
        var all: [JSONValue] = []
        while true {
            let page = try await rest("GET", table, query: [.init(name: "select", value: columns), .init(name: "order", value: "\(key).asc"),
                                                            .init(name: "limit", value: "\(Self.pageSize)"), .init(name: "offset", value: "\(all.count)")]).array ?? []
            all += page
            if page.count < Self.pageSize { return all }
        }
    }

    public func rpc(_ name: String, _ arguments: [String: JSONValue]) async throws -> JSONValue {
        try await rest("POST", "rpc/\(name)", body: .object(arguments))
    }

    public func perform(_ write: RemoteWrite) async throws {
        switch write {
        case .insert(let table, let rows, let onConflict, let merge):
            _ = try await rest("POST", table, query: [.init(name: "on_conflict", value: onConflict)], body: .array(rows),
                               prefer: "resolution=\(merge ? "merge" : "ignore")-duplicates,return=minimal")
        case .update(let table, let key, let id, let fields):
            _ = try await rest("PATCH", table, query: [.init(name: key, value: "eq.\(id)")], body: .object(fields), prefer: "return=minimal")
        case .delete(let table, let match):
            precondition(!match.isEmpty, "a delete needs a filter")
            _ = try await rest("DELETE", table, query: match.sorted { $0.key < $1.key }.map { .init(name: $0.key, value: "eq.\($0.value)") }, prefer: "return=minimal")
        case .rpc(let name, let arguments): _ = try await rpc(name, arguments)
        case .site(let path, let body): _ = try await site(SiteRequest(.post, path, body: body))
        case .deleteTodo(let id): try await deleteTodo(id)
        }
    }

    /// Asks the site to delete the To Do task first. The site's push route reads a column the live database doesn't have yet
    /// (migration 20261009010000), so it answers 404 for every todo: one that was never linked is still safe to delete.
    private func deleteTodo(_ id: String) async throws {
        do {
            _ = try await site(SiteRequest(.post, "/api/microsoft/todo/push", body: ["todo_id": .string(id), "action": "delete"]))
        } catch let error as StudyError where !error.isTransient || error == .siteRejectedSession {
            let row = try await rest("GET", "todos", query: [.init(name: "select", value: "mstodo_task_id"), .init(name: "id", value: "eq.\(id)")]).array?.first
            if row?["mstodo_task_id"].string != nil {
                throw StudyError.server(status: 409, message: "Not deleted: Microsoft To Do still has it. Delete it there, or fix the To Do sync on the website.")
            }
        }
        _ = try await rest("DELETE", "todos", query: [.init(name: "id", value: "eq.\(id)")], prefer: "return=minimal")
    }

    // MARK: The site's API routes

    public func site(_ r: SiteRequest) async throws -> JSONValue {
        var url = URLComponents(url: config.siteURL.appending(path: r.path), resolvingAgainstBaseURL: false)!
        if !r.query.isEmpty {
            url.queryItems = r.query.sorted { $0.key < $1.key }.map { .init(name: $0.key, value: $0.value) }
            url.percentEncodedQuery = url.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        }
        return try await sendToSite(URLRequest(r.method.rawValue, url.url!, json: r.body, timeout: r.timeout))
    }

    public func upload(path: String, field: String, fileName: String, mimeType: String, data: Data, fields: [String: String]) async throws -> JSONValue {
        let boundary = "study-\(UUID().uuidString)"
        var body = Data()
        for (name, value) in fields.sorted(by: { $0.key < $1.key }) {
            body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"\r\n\r\n\(value)\r\n".utf8))
        }
        let safeName = fileName.replacingOccurrences(of: "\"", with: "'").replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: "")
        body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(field)\"; filename=\"\(safeName)\"\r\nContent-Type: \(mimeType)\r\n\r\n".utf8))
        body.append(data)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        var request = URLRequest("POST", config.siteURL.appending(path: path), timeout: 60)
        request.httpBody = body
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        return try await sendToSite(request)
    }

    private func sendToSite(_ unsigned: URLRequest) async throws -> JSONValue {
        for attempt in 0...1 {
            var request = unsigned
            let session = try await auth.validSession(forceRefresh: attempt == 1)
            request.setValue(SessionCookie.header(for: session, projectRef: config.projectRef), forHTTPHeaderField: "Cookie")
            let (data, response) = try await http.send(request)
            let isPage = response.value(forHTTPHeaderField: "Content-Type")?.contains("text/html") == true
            let status = response.statusCode
            if (300..<400).contains(status) || status == 401 || ((200..<300).contains(status) && isPage) {
                if attempt == 0 { continue }
                throw StudyError.siteRejectedSession
            }
            if (200..<300).contains(status) { return Reply.json(data) }
            throw Self.siteFailure(Reply.json(data), data, status)
        }
        throw StudyError.siteRejectedSession
    }

    static func siteFailure(_ json: JSONValue, _ data: Data, _ status: Int) -> StudyError {
        let code = json["error"].string ?? ""
        if json["state"].string == "needs_reconnect" || json["state"].string == "not_connected" { return .reconnectNeeded("Microsoft") }
        switch code {
        case "reconnect_required", "google_reauth_required": return .reconnectNeeded("Google Calendar")
        case "not_configured": return .server(status: 409, message: "The timetable isn't set up on the website.")
        case "starling_not_configured": return .server(status: 409, message: "Starling isn't set up on the website.")
        default: break
        }
        // Codes like "calendar_fetch_failed" are for programs; sentences are for people.
        if json["message"].string == nil, !code.isEmpty, !code.contains(" ") {
            return .server(status: status, message: "The dashboard site couldn't do that (\(code.replacingOccurrences(of: "_", with: " "))).")
        }
        return Reply.failure(data, status)
    }
}
