import Foundation

/// A JavaScript regular expression, run by ICU. `\b`, `\w` and `\d` are narrowed to ASCII as
/// JavaScript reads them, and offsets are UTF-16 units, as JavaScript's `index` and `slice` count.
struct JSRegex: Sendable {
    struct Match: Sendable {
        /// Group 0 first; nil for a group that didn't take part.
        let groups: [String?]
        let index: Int, length: Int
        var end: Int { index + length }
        subscript(_ i: Int) -> String? { i < groups.count ? groups[i] : nil }
    }

    private let re: NSRegularExpression

    init(_ pattern: String, _ flags: String = "") {
        let word = "[A-Za-z0-9_]"
        let boundary = "(?:(?<=\(word))(?!\(word))|(?<!\(word))(?=\(word)))"
        let p = pattern.replacingOccurrences(of: "\\b", with: boundary)
            .replacingOccurrences(of: "\\w", with: word)
            .replacingOccurrences(of: "\\d", with: "[0-9]")
        var options: NSRegularExpression.Options = []
        if flags.contains("i") { options.insert(.caseInsensitive) }
        if flags.contains("m") { options.insert(.anchorsMatchLines) }
        if flags.contains("s") { options.insert(.dotMatchesLineSeparators) }
        re = try! NSRegularExpression(pattern: p, options: options)
    }

    private func match(_ r: NSTextCheckingResult, in s: NSString) -> Match {
        Match(groups: (0..<r.numberOfRanges).map { r.range(at: $0).location == NSNotFound ? nil : s.substring(with: r.range(at: $0)) },
              index: r.range.location, length: r.range.length)
    }

    func test(_ s: String) -> Bool { re.firstMatch(in: s, range: NSRange(location: 0, length: s.utf16.count)) != nil }
    func exec(_ s: String) -> Match? {
        re.firstMatch(in: s, range: NSRange(location: 0, length: s.utf16.count)).map { match($0, in: s as NSString) }
    }
    /// Every match, as `matchAll` with the `g` flag.
    func all(_ s: String) -> [Match] {
        re.matches(in: s, range: NSRange(location: 0, length: s.utf16.count)).map { match($0, in: s as NSString) }
    }
    /// `replace` with the `g` flag; `template` uses `$1`.
    func replacingAll(_ s: String, with template: String) -> String {
        re.stringByReplacingMatches(in: s, range: NSRange(location: 0, length: s.utf16.count), withTemplate: template)
    }
    /// `replace` without the `g` flag.
    func replacingFirst(_ s: String, with template: String) -> String {
        let ns = s as NSString
        guard let r = re.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) else { return s }
        return ns.replacingCharacters(in: r.range, with: re.replacementString(for: r, in: s, offset: 0, template: template))
    }
    /// `split` by this expression (no capture groups).
    func split(_ s: String) -> [String] {
        let ns = s as NSString
        var out: [String] = [], from = 0
        for m in all(s) where m.length > 0 || (m.index > 0 && m.index < ns.length) {
            out.append(ns.substring(with: NSRange(location: from, length: m.index - from)))
            from = m.end
        }
        out.append(ns.substring(from: from))
        return out
    }
}

extension String {
    /// `slice(from, to)` in UTF-16 units, negative counting from the end.
    func jsSlice(_ from: Int, _ to: Int? = nil) -> String {
        let ns = self as NSString, n = ns.length
        let a = from < 0 ? max(n + from, 0) : min(from, n)
        let end = to ?? n
        let b = end < 0 ? max(n + end, 0) : min(end, n)
        return a < b ? ns.substring(with: NSRange(location: a, length: b - a)) : ""
    }
    /// JavaScript's `trim`.
    var jsTrimmed: String { trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\u{FEFF}"))) }
}
