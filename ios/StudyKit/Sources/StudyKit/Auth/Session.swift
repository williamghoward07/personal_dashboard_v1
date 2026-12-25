import CryptoKit
import Foundation

/// A Supabase session, kept as the token endpoint returned it.
public struct StudySession: Codable, Sendable, Hashable {
    public var accessToken: String
    public var refreshToken: String
    /// Seconds since 1970.
    public var expiresAt: Int
    public var userID: String
    public var email: String?

    public init(accessToken: String, refreshToken: String, expiresAt: Int, userID: String, email: String? = nil) {
        self.accessToken = accessToken; self.refreshToken = refreshToken; self.expiresAt = expiresAt
        self.userID = userID; self.email = email
    }

    init?(tokenResponse json: JSONValue, now: Date) {
        guard let access = json["access_token"].string, let refresh = json["refresh_token"].string, let user = json["user"]["id"].string else { return nil }
        self.init(accessToken: access, refreshToken: refresh,
                  expiresAt: json["expires_at"].int ?? Int(now.timeIntervalSince1970) + (json["expires_in"].int ?? 3600),
                  userID: user, email: json["user"]["email"].string)
    }

    /// The site refreshes a session with under 90 seconds left, so the app renews well before that.
    public func needsRefresh(now: Date = Date()) -> Bool { Double(expiresAt) - now.timeIntervalSince1970 < 300 }
}

/// The cookie `@supabase/ssr` reads (0.12.4: utils/chunker.js, cookies.js), so the live site accepts the app's session.
public enum SessionCookie {
    static let maxChunk = 3180
    /// Sent in place of the real refresh token. The site only needs the access token, and this way it can never rotate the app's session.
    static let placeholderRefreshToken = "held-by-app"

    public static func chunks(for session: StudySession, projectRef: String) -> [(name: String, value: String)] {
        let json: JSONValue = ["access_token": .string(session.accessToken), "refresh_token": .string(placeholderRefreshToken),
                               "expires_at": .init(session.expiresAt), "expires_in": 3600, "token_type": "bearer",
                               "user": ["id": .string(session.userID)]]
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let value = "base64-" + ((try? encoder.encode(json)) ?? Data()).base64URL
        let name = "sb-\(projectRef)-auth-token"
        guard value.count > maxChunk else { return [(name, value)] }
        // Base64url and "-" never need escaping, so slicing by length matches createChunks exactly.
        let chars = Array(value)
        return stride(from: 0, to: chars.count, by: maxChunk).enumerated().map { i, at in
            ("\(name).\(i)", String(chars[at..<min(at + maxChunk, chars.count)]))
        }
    }

    public static func header(for session: StudySession, projectRef: String) -> String {
        chunks(for: session, projectRef: projectRef).map { "\($0.name)=\($0.value)" }.joined(separator: "; ")
    }
}

/// Proof Key for Code Exchange, S256.
public struct PKCE: Sendable {
    public let verifier: String
    public var challenge: String { Data(SHA256.hash(data: Data(verifier.utf8))).base64URL }
    public init(verifier: String? = nil) {
        self.verifier = verifier ?? Data((0..<48).map { _ in UInt8.random(in: 0...255) }).base64URL   // SystemRandomNumberGenerator is cryptographic
    }
}

extension Data {
    var base64URL: String {
        base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }
}
