import Foundation

/// Google sign-in through Supabase, and one always-fresh session for everything else.
public actor AuthClient {
    public let config: StudyConfig
    private let http: any HTTPTransport, storage: any SessionStorage
    private var session: StudySession?
    private var loaded = false
    private var refreshing: Task<StudySession, any Error>?
    private var server: LoopbackServer?

    public init(config: StudyConfig, http: any HTTPTransport = URLSessionTransport(), storage: (any SessionStorage)? = nil) {
        self.config = config; self.http = http
        self.storage = storage ?? KeychainSessionStorage(service: config.keychainService, accessGroup: config.keychainAccessGroup)
    }

    public func current() throws -> StudySession? {
        if !loaded { session = try storage.load(); loaded = true }
        return session
    }

    /// A session with at least five minutes left. Concurrent callers share one refresh, because a refresh token works once.
    public func validSession(forceRefresh: Bool = false) async throws -> StudySession {
        guard let session = try current() else { throw StudyError.signInNeeded }
        if !forceRefresh, !session.needsRefresh() { return session }
        if let refreshing { return try await refreshing.value }
        let task = Task { try await refresh(session) }
        refreshing = task
        defer { refreshing = nil }
        return try await task.value
    }

    private func refresh(_ old: StudySession) async throws -> StudySession {
        do {
            let new = try await token(grant: "refresh_token", body: ["refresh_token": .string(old.refreshToken)])
            if session?.userID == old.userID { try keep(new) }   // unless the user signed out meanwhile
            return new
        } catch StudyError.server(let status, _) where (400..<500).contains(status) && status != 429 && status != 408 {
            // The refresh token is spent or revoked. Cached data stays; only a new sign-in helps.
            if session == old { try keep(nil) }
            throw StudyError.signInNeeded
        }
    }

    private func token(grant: String, body: JSONValue) async throws -> StudySession {
        var request = URLRequest("POST", config.supabaseURL.appending(path: "auth/v1/token").appending(queryItems: [.init(name: "grant_type", value: grant)]), json: body)
        request.setValue(config.publishableKey, forHTTPHeaderField: "apikey")
        let (data, response) = try await http.send(request)
        guard response.statusCode == 200 else { throw Reply.failure(data, response.statusCode) }
        guard let new = StudySession(tokenResponse: Reply.json(data), now: Date()) else { throw StudyError.signInFailed("the reply had no session") }
        return new
    }

    private func keep(_ new: StudySession?) throws { session = new; loaded = true; try storage.save(new) }

    /// The page to open for Google sign-in. Plain identity only: asking for calendar access here would hand the app a Google token
    /// that only the site can store, and the site keeps its own.
    public nonisolated func authorizeURL(_ pkce: PKCE) -> URL {
        config.supabaseURL.appending(path: "auth/v1/authorize").appending(queryItems: [
            .init(name: "provider", value: "google"), .init(name: "redirect_to", value: config.redirectURL.absoluteString),
            .init(name: "code_challenge", value: pkce.challenge), .init(name: "code_challenge_method", value: "s256"),
        ])
    }

    /// Runs the whole sign-in. `authenticate` opens a URL in a web authentication session and returns the callback, e.g. SwiftUI's
    /// `webAuthenticationSession.authenticate(using:callbackURLScheme:)`.
    @discardableResult
    public func signIn(timeout: Duration = .seconds(300), authenticate: @escaping @Sendable (_ url: URL, _ scheme: String) async throws -> URL) async throws -> StudySession {
        let pkce = PKCE(), url = authorizeURL(pkce), scheme = config.callbackScheme
        let server = LoopbackServer(port: config.loopbackPort, scheme: scheme)
        try await server.start()
        self.server = server
        defer { self.server = nil; Task { await server.stop() } }
        let callback = try await withThrowingTaskGroup(of: URL.self) { group in
            group.addTask {
                do { return try await authenticate(url, scheme) } catch let error as NSError
                    where error.domain == "com.apple.AuthenticationServices.WebAuthenticationSession" && error.code == 1 { throw StudyError.signInCancelled }
            }
            group.addTask { try await Task.sleep(for: timeout); throw StudyError.signInFailed("it took too long") }
            defer { group.cancelAll() }
            return try await group.next()!
        }
        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        guard let code = value("code") else { throw StudyError.signInFailed(value("error_description") ?? value("error") ?? "no code came back") }
        let new = try await token(grant: "pkce", body: ["auth_code": .string(code), "code_verifier": .string(pkce.verifier)])
        try keep(new)
        return new
    }

    /// Call when the app becomes active, in case iOS closed the listener while Will was in another app.
    public func resumeSignIn() async { await server?.reopen() }

    /// Forgets the session here and asks Supabase to end this device's session only.
    public func signOut() async {
        let old = try? current()
        try? keep(nil)
        guard let old else { return }
        var request = URLRequest("POST", config.supabaseURL.appending(path: "auth/v1/logout").appending(queryItems: [.init(name: "scope", value: "local")]))
        request.setValue(config.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(old.accessToken)", forHTTPHeaderField: "Authorization")
        _ = try? await http.send(request)
    }
}
