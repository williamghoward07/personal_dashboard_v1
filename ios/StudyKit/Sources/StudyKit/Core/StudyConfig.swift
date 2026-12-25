import Foundation

/// Where the kit connects and where it keeps things. Nothing here is secret: the publishable key only opens what row-level security allows.
public struct StudyConfig: Sendable {
    public var supabaseURL: URL
    public var publishableKey: String
    /// The live dashboard, whose API routes do what the app can't (Google, Microsoft, Starling, AI).
    public var siteURL: URL
    /// The app's own URL scheme, which the loopback page redirects to.
    public var callbackScheme: String
    /// 3000 is the only localhost port on the project's redirect list.
    public var loopbackPort: UInt16
    public var keychainService: String
    public var keychainAccessGroup: String?
    /// Cache and queued writes. Nil keeps everything in memory.
    public var storageDirectory: URL?

    public init(callbackScheme: String, keychainService: String, storageDirectory: URL?, keychainAccessGroup: String? = nil,
                loopbackPort: UInt16 = 3000,
                supabaseURL: URL = URL(string: "https://ngkazwhmkzsuvtkleynr.supabase.co")!,
                publishableKey: String = "sb_publishable_nJjNobcSQbWb-xKuoJCANg_XRD5iFQE",
                siteURL: URL = URL(string: "https://personaldashboardv1-topaz.vercel.app")!) {
        self.callbackScheme = callbackScheme; self.keychainService = keychainService; self.storageDirectory = storageDirectory
        self.keychainAccessGroup = keychainAccessGroup; self.loopbackPort = loopbackPort
        self.supabaseURL = supabaseURL; self.publishableKey = publishableKey; self.siteURL = siteURL
    }

    /// The first label of the project host, which names the session cookie.
    public var projectRef: String { supabaseURL.host()?.split(separator: ".").first.map(String.init) ?? "" }
    public var redirectURL: URL { URL(string: "http://localhost:\(loopbackPort)/auth/callback")! }
}
