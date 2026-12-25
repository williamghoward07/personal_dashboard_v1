import Foundation
import Testing
@testable import StudyKit

/// Replies from a script, and a record of what was asked.
final class ScriptedHTTP: HTTPTransport, @unchecked Sendable {
    typealias Handler = @Sendable (URLRequest) throws -> (Int, String, [String: String])
    private let lock = NSLock()
    private var _requests: [URLRequest] = []
    private let handler: Handler
    init(_ handler: @escaping Handler) { self.handler = handler }
    var requests: [URLRequest] { lock.withLock { _requests } }
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        lock.withLock { _requests.append(request) }
        await Task.yield()
        let (status, body, headers) = try handler(request)
        return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: ["Content-Type": "application/json"].merging(headers) { $1 })!)
    }
}

let testConfig = StudyConfig(callbackScheme: "studytest", keychainService: "test", storageDirectory: nil, loopbackPort: 38_417,
                             supabaseURL: URL(string: "https://abcdefghijklmnopqrst.supabase.co")!, publishableKey: "sb_publishable_test",
                             siteURL: URL(string: "https://dashboard.example")!)
func testSession(expiresIn seconds: Double = 3600, access: String = "access-1") -> StudySession {
    StudySession(accessToken: access, refreshToken: "refresh-1", expiresAt: Int(Date().timeIntervalSince1970 + seconds), userID: "user-1")
}
let tokenReply = #"{"access_token":"access-2","refresh_token":"refresh-2","expires_in":3600,"token_type":"bearer","user":{"id":"user-1","email":"demo@example.com"}}"#

struct AuthTests {
    @Test func pkceMatchesTheRFC7636Example() {
        #expect(PKCE(verifier: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk").challenge == "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
        #expect(PKCE().verifier.count == 64)
        #expect(PKCE().verifier != PKCE().verifier)
    }

    @Test func authorizeURLAsksOnlyForIdentity() throws {
        let url = AuthClient(config: testConfig, storage: MemorySessionStorage()).authorizeURL(PKCE(verifier: "v"))
        let q = Dictionary(uniqueKeysWithValues: try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems).map { ($0.name, $0.value ?? "") })
        #expect(url.path() == "/auth/v1/authorize")
        #expect(q["provider"] == "google" && q["code_challenge_method"] == "s256" && q["redirect_to"] == "http://localhost:38417/auth/callback")
        #expect(q["scopes"] == nil && q["access_type"] == nil && q["prompt"] == nil)
    }

    @Test func signInRunsThroughTheRealLoopbackListener() async throws {
        let http = ScriptedHTTP { _ in (200, tokenReply, [:]) }
        let storage = MemorySessionStorage()
        let auth = AuthClient(config: testConfig, http: http, storage: storage)
        // Stands in for the browser: follows Supabase's redirect to localhost and reports where the listener sends it.
        let session = try await auth.signIn { url, scheme in
            #expect(scheme == "studytest")
            let browser = URLSessionTransport()
            let (_, stray) = try await browser.send(URLRequest(url: URL(string: "http://localhost:38417/favicon.ico")!))
            #expect(stray.statusCode == 404)
            let (_, response) = try await browser.send(URLRequest(url: URL(string: "http://localhost:38417/auth/callback?code=abc-123")!))
            #expect(response.statusCode == 302)
            return URL(string: try #require(response.value(forHTTPHeaderField: "Location")))!
        }
        #expect(session.accessToken == "access-2" && session.email == "demo@example.com")
        #expect(storage.load() == session)
        let body = try JSONDecoder().decode(JSONValue.self, from: #require(http.requests.first?.httpBody))
        #expect(body["auth_code"] == "abc-123" && body["code_verifier"].string?.count == 64)
        #expect(http.requests.first?.url?.query() == "grant_type=pkce")
        // Closed after one use.
        await #expect(throws: (any Error).self) {
            for _ in 0..<20 { _ = try await URLSessionTransport().send(URLRequest(url: URL(string: "http://localhost:38417/auth/callback?code=x")!, timeoutInterval: 1)); try await Task.sleep(for: .milliseconds(50)) }
        }
    }

    @Test func aRefusedSignInSaysWhy() async throws {
        let config = StudyConfig(callbackScheme: "studytest", keychainService: "t", storageDirectory: nil, loopbackPort: 38_418)
        let auth = AuthClient(config: config, http: ScriptedHTTP { _ in (500, "", [:]) }, storage: MemorySessionStorage())
        await #expect(throws: StudyError.signInFailed("Access denied")) {
            try await auth.signIn { _, _ in URL(string: "studytest://auth?error=access_denied&error_description=Access%20denied")! }
        }
    }

    @Test func aTakenPortIsNamed() async throws {
        // Hold both loopback addresses without address reuse, as another program would.
        let sockets = [AF_INET, AF_INET6].map { family -> Int32 in
            let s = socket(family, SOCK_STREAM, 0)
            if family == AF_INET {
                var a = sockaddr_in(); a.sin_family = sa_family_t(AF_INET); a.sin_port = in_port_t(38_419).bigEndian; a.sin_addr.s_addr = inet_addr("127.0.0.1")
                _ = withUnsafePointer(to: &a) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(s, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } }
            } else {
                var a = sockaddr_in6(); a.sin6_family = sa_family_t(AF_INET6); a.sin6_port = in_port_t(38_419).bigEndian; a.sin6_addr = in6addr_loopback
                _ = withUnsafePointer(to: &a) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(s, $0, socklen_t(MemoryLayout<sockaddr_in6>.size)) } }
            }
            listen(s, 1); return s
        }
        defer { sockets.forEach { close($0) } }
        await #expect(throws: StudyError.portInUse(38_419)) { try await LoopbackServer(port: 38_419, scheme: "x").start() }
    }

    @Test func concurrentCallersShareOneRefresh() async throws {
        let http = ScriptedHTTP { _ in (200, tokenReply, [:]) }
        let auth = AuthClient(config: testConfig, http: http, storage: MemorySessionStorage(testSession(expiresIn: 60)))
        try await withThrowingTaskGroup(of: String.self) { g in
            for _ in 0..<10 { g.addTask { try await auth.validSession().accessToken } }
            for try await token in g { #expect(token == "access-2") }
        }
        #expect(http.requests.count == 1)
    }

    @Test func aSpentRefreshTokenSignsOutButBeingOfflineDoesNot() async throws {
        let spent = MemorySessionStorage(testSession(expiresIn: 0))
        await #expect(throws: StudyError.signInNeeded) {
            try await AuthClient(config: testConfig, http: ScriptedHTTP { _ in (400, #"{"msg":"Invalid Refresh Token"}"#, [:]) }, storage: spent).validSession()
        }
        #expect(spent.load() == nil)
        let offline = MemorySessionStorage(testSession(expiresIn: 0))
        await #expect(throws: StudyError.offline) {
            try await AuthClient(config: testConfig, http: ScriptedHTTP { _ in throw StudyError.offline }, storage: offline).validSession()
        }
        #expect(offline.load() != nil)
    }

    /// The same file is read by lib/supabase/app-session-cookie.test.ts, which feeds it to the real @supabase/ssr.
    @Test(arguments: ["short", "chunked"]) func cookieMatchesTheSharedFixture(_ name: String) throws {
        let url = try #require(Bundle.module.url(forResource: "session-cookies", withExtension: "json", subdirectory: "Fixtures"))
        let fixture = try JSONDecoder().decode(JSONValue.self, from: Data(contentsOf: url))[name]
        let session = StudySession(accessToken: String(repeating: "a", count: try #require(fixture["accessTokenLength"].int)), refreshToken: "secret-refresh-token",
                                   expiresAt: 4_102_444_800, userID: "00000000-0000-4000-8000-000000000001")
        let chunks = SessionCookie.chunks(for: session, projectRef: "abcdefghijklmnopqrst")
        #expect(chunks.map { JSONValue.object(["name": .string($0.name), "value": .string($0.value)]) } == fixture["cookies"].array)
        let joined = chunks.map(\.value).joined().dropFirst("base64-".count)
        #expect(!joined.contains(Data("secret-refresh".utf8).base64URL.prefix(12)))
    }
}
