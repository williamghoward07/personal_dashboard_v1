import Foundation

public enum StudyError: Error, Sendable, Equatable {
    /// No connection, or the server didn't answer.
    case offline
    /// There is no usable session: the user has to sign in.
    case signInNeeded
    case signInCancelled
    case signInFailed(String)
    /// Another program on this device is using the sign-in port.
    case portInUse(UInt16)
    /// The dashboard site refused the app's session, though Supabase accepts it.
    case siteRejectedSession
    /// A service linked on the web (Google, Microsoft) has to be reconnected there.
    case reconnectNeeded(String)
    case server(status: Int, message: String)

    /// Worth sending again later, unchanged.
    public var isTransient: Bool {
        switch self {
        case .offline, .signInNeeded, .siteRejectedSession: true
        case .server(let status, _): status >= 500 || status == 429 || status == 408
        default: false
        }
    }
}

extension StudyError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .offline: "Can't connect. Check your internet connection."
        case .signInNeeded: "Sign in again to sync."
        case .signInCancelled: "Sign-in was cancelled."
        case .signInFailed(let m): "Sign-in didn't work: \(m)"
        case .portInUse(let p): "Another program is using port \(p), which sign-in needs. Quit it (often a dev server) and try again."
        case .siteRejectedSession: "The dashboard site didn't accept this app's sign-in. Your own data still syncs; try again later."
        case .reconnectNeeded(let s): "\(s) needs reconnecting on the dashboard website."
        case .server(_, let m): m
        }
    }
}
