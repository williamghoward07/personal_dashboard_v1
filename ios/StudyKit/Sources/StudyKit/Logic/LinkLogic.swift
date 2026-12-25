import Foundation

/// URL rules shared by every "add a link" flow (lib/utils/url.ts).
/// `parse` mirrors the parts of the browser's `new URL()` those rules rely on.
public enum LinkLogic {
    /// Parses a typed URL, adding https:// when the scheme is missing.
    public static func normalize(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        return (parse(trimmed) ?? parse("https://\(trimmed)"))?.string
    }

    /// Meant as a link rather than words: no spaces, and a scheme or a dotted host.
    public static func looksLikeUrl(_ text: String) -> Bool {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty || t.contains(where: \.isWhitespace) { return false }
        if t.prefixMatch(of: /(?i)https?:\/\//) != nil { return normalize(t) != nil }
        return t.wholeMatch(of: /(?i)(www\.)?[a-z0-9-]+(\.[a-z0-9-]+)*\.[a-z]{2,}([\/?#:].*)?/) != nil
    }

    /// Ignores scheme, "www.", host case, trailing slash and fragment; query strings still count.
    public static func urlKey(_ raw: String) -> String? {
        guard let normalized = normalize(raw), let url = parse(normalized) else { return nil }
        let host = url.host.replacing(/^www\./, with: "")
        let path = url.path.replacing(/\/+$/, with: "")
        let query = url.query.isEmpty ? "" : "?\(url.query)"
        return "\(host)\(url.port.map { ":\($0)" } ?? "")\(path)\(query)"
    }

    /// The first existing item whose URL matches `rawUrl`.
    public static func findDuplicate<T>(_ items: [T], _ rawUrl: String, url: (T) -> String) -> T? {
        guard let key = urlKey(rawUrl) else { return nil }
        return items.first { urlKey(url($0)) == key }
    }

    /// The host without "www.", or the input when it isn't a URL.
    public static func domainOf(_ url: String) -> String {
        guard let parsed = parse(url.trimmingCharacters(in: .whitespacesAndNewlines)) else { return url }
        return parsed.host.replacing(/^www\./, with: "")
    }

    // MARK: Parsing

    private struct Parsed {
        var scheme: String
        var special = false
        var user = "", host = "", path = "", query = "", fragment: String?
        var port: Int?
        var string: String {
            let q = query.isEmpty ? "" : "?\(query)", f = fragment.map { "#\($0)" } ?? ""
            if !special { return "\(scheme):\(path)\(q)\(f)" }
            return "\(scheme)://\(user.isEmpty ? "" : "\(user)@")\(host)\(port.map { ":\($0)" } ?? "")\(path)\(q)\(f)"
        }
    }

    private static let defaultPorts = ["http": 80, "https": 443, "ws": 80, "wss": 443, "ftp": 21]

    private static func parse(_ input: String) -> Parsed? {
        guard let m = input.prefixMatch(of: /([a-zA-Z][a-zA-Z0-9+.\-]*):/) else { return nil }
        var url = Parsed(scheme: m.1.lowercased())
        var rest = String(input[m.range.upperBound...])
        if let hash = rest.firstIndex(of: "#") {
            url.fragment = escape(String(rest[rest.index(after: hash)...]))
            rest = String(rest[..<hash])
        }
        if let mark = rest.firstIndex(of: "?") {
            url.query = escape(String(rest[rest.index(after: mark)...]))
            rest = String(rest[..<mark])
        }
        guard let defaultPort = defaultPorts[url.scheme] else {
            url.path = escape(rest, keepingSpaces: true)
            return url
        }
        url.special = true
        rest = String(rest.replacing("\\", with: "/").drop { $0 == "/" })
        let slash = rest.firstIndex(of: "/") ?? rest.endIndex
        var authority = String(rest[..<slash])
        if let at = authority.lastIndex(of: "@") {
            url.user = String(authority[..<at])
            authority = String(authority[authority.index(after: at)...])
        }
        if let colon = authority.lastIndex(of: ":"), !authority[colon...].contains("]") {
            let text = authority[authority.index(after: colon)...]
            if !text.isEmpty {
                guard text.allSatisfy({ $0.isASCII && $0.isNumber }), let port = Int(text), port <= 65535 else { return nil }
                if port != defaultPort { url.port = port }
            }
            authority = String(authority[..<colon])
        }
        let forbidden: Set<Character> = [" ", "<", ">", "^", "|", "%", "\t", "\n"]
        if authority.isEmpty || authority.contains(where: forbidden.contains) { return nil }
        url.host = authority.lowercased()
        url.path = escape(resolveDots(String(rest[slash...])))
        return url
    }

    /// Resolves "." and ".." segments; always starts with "/".
    private static func resolveDots(_ path: String) -> String {
        if path.isEmpty { return "/" }
        let parts = path.dropFirst().split(separator: "/", omittingEmptySubsequences: false)
        var out: [Substring] = []
        for (i, part) in parts.enumerated() {
            if part == "." || part == ".." {
                if part == ".." { _ = out.popLast() }
                if i == parts.count - 1 { out.append("") }
            } else { out.append(part) }
        }
        return "/" + out.joined(separator: "/")
    }

    /// Percent-encodes what a browser would: controls, non-ASCII, and a few delimiters.
    private static func escape(_ s: String, keepingSpaces: Bool = false) -> String {
        var out = ""
        for byte in s.utf8 {
            let c = Character(UnicodeScalar(byte))
            if byte > 0x20 && byte < 0x7F && !"\"<>`{}".contains(c) || (keepingSpaces && byte == 0x20) { out.append(c) }
            else { out += String(format: "%%%02X", byte) }
        }
        return out
    }
}
