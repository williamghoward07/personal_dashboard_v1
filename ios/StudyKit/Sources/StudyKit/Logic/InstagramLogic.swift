import Foundation

/// The following.json import, the follows list and person matching (lib/instagram).
/// Works on the user's own export only: no Instagram API or scraping.
public enum InstagramLogic {
    // MARK: Import

    public struct ParsedFollow: Codable, Sendable, Hashable {
        public var handle, followedAt: String
        public init(handle: String, followedAt: String) { self.handle = handle; self.followedAt = followedAt }
        enum CodingKeys: String, CodingKey { case handle, followedAt = "followed_at" }
    }

    public enum ParseResult: Sendable, Hashable {
        case follows([ParsedFollow])
        case failure(String)
    }

    /// Handles both export shapes: the handle in `string_list_data[0].value`, or in `title`.
    public static func parseFollowingExport(_ json: String) -> ParseResult {
        guard let data = try? JSONDecoder().decode(JSONValue.self, from: Data(json.utf8)) else {
            return .failure("That isn't valid JSON.")
        }
        guard data.object != nil else {
            return .failure("Expected a JSON object with a \"relationships_following\" list — is this following.json?")
        }
        guard let list = data["relationships_following"].array else {
            return .failure("Missing \"relationships_following\" — is this following.json from the Instagram export?")
        }
        var seen: Set<String> = [], follows: [ParsedFollow] = []
        for (i, entry) in list.enumerated() {
            if entry.object == nil && entry.array == nil { return .failure("Entry #\(i + 1) is not an object.") }
            guard let item = entry["string_list_data"].array?.first else {
                return .failure("Entry #\(i + 1) has no \"string_list_data\".")
            }
            guard let raw = item["value"].string ?? entry["title"].string,
                  !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return .failure("Entry #\(i + 1) has no \"value\" (handle).")
            }
            guard let timestamp = item["timestamp"].number, timestamp.isFinite else {
                return .failure("Entry #\(i + 1) (\"\(raw)\") has no numeric \"timestamp\".")
            }
            let handle = String(raw.trimmingCharacters(in: .whitespacesAndNewlines).drop { $0 == "@" }).lowercased()
            if handle.wholeMatch(of: /[a-z0-9._]{1,30}/) == nil {
                return .failure("\"\(raw)\" isn't a valid Instagram handle.")
            }
            if !seen.insert(handle).inserted { continue }
            follows.append(ParsedFollow(handle: handle,
                                        followedAt: Instant.string(Date(timeIntervalSince1970: timestamp))))
        }
        return follows.isEmpty ? .failure("No follows found in \"relationships_following\".") : .follows(follows)
    }

    // MARK: List

    public enum Status: String, Sendable, Hashable, CaseIterable { case all, linked, unlinked }
    public enum Sort: String, Sendable, Hashable, CaseIterable {
        case followedDesc = "followed_desc", followedAsc = "followed_asc"
        case handleAsc = "handle_asc", displayNameAsc = "display_name_asc"
    }

    /// `category`: nil for any, "" for uncategorised, otherwise an exact match.
    public static func filter(_ follows: [InstagramFollow], query: String = "", status: Status = .all,
                              category: String? = nil) -> [InstagramFollow] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return follows.filter { f in
            let linked = f.personId?.isEmpty == false
            if status == .linked && !linked { return false }
            if status == .unlinked && linked { return false }
            if let category, category.isEmpty ? f.category?.isEmpty == false : f.category != category { return false }
            return q.isEmpty || [f.handle, f.displayName, f.note, f.category].contains { $0?.lowercased().contains(q) ?? false }
        }
    }

    public static func sort(_ follows: [InstagramFollow], by sort: Sort) -> [InstagramFollow] {
        follows.stableSorted { a, b in
            switch sort {
            case .followedDesc: compare(b.followedAt, a.followedAt)
            case .followedAsc: compare(a.followedAt, b.followedAt)
            case .handleAsc: compareText(a.handle, b.handle)
            case .displayNameAsc: compareText(a.displayName ?? a.handle, b.displayName ?? b.handle)
            }
        }
    }

    public struct Counts: Sendable, Hashable {
        public let all, linked, unlinked, linkRatePercent: Int
        public init(all: Int, linked: Int) {
            self.all = all; self.linked = linked; unlinked = all - linked
            linkRatePercent = all == 0 ? 0 : jsRound(Double(linked) / Double(all) * 100)
        }
    }
    public static func counts(_ follows: [InstagramFollow]) -> Counts {
        Counts(all: follows.count, linked: follows.count { $0.personId?.isEmpty == false })
    }

    /// The categories in use, sorted.
    public static func categories(_ follows: [InstagramFollow]) -> [String] {
        Set(follows.compactMap(\.category).filter { !$0.isEmpty }).sorted()
    }

    // MARK: Export

    public struct ExportRow: Sendable, Hashable {
        public var handle: String
        public var displayName: String?
        public var followedAt: String
        public var category, note, personFullName: String?
        public init(handle: String, displayName: String? = nil, followedAt: String, category: String? = nil,
                    note: String? = nil, personFullName: String? = nil) {
            self.handle = handle; self.displayName = displayName; self.followedAt = followedAt
            self.category = category; self.note = note; self.personFullName = personFullName
        }
    }

    public static func buildCsv(_ rows: [ExportRow]) -> String {
        func field(_ v: String) -> String {
            v.unicodeScalars.contains { $0 == "\"" || $0 == "," || $0 == "\n" }
                ? "\"\(v.replacing("\"", with: "\"\""))\"" : v
        }
        let lines = rows.map { r in
            [r.handle, r.displayName ?? "", String(r.followedAt.prefix(10)), r.category ?? "", r.note ?? "",
             r.personFullName ?? ""].map(field).joined(separator: ",")
        }
        return (["handle,display_name,followed_at,category,note,linked_person"] + lines).joined(separator: "\n")
    }

    public static func exportFilename(now: Date) -> String { "instagram-follows-\(LondonDay.key(now)).csv" }

    // MARK: Matching (local heuristic, no AI)

    public static func normalizeForMatch(_ s: String) -> String {
        var plain = String.UnicodeScalarView()
        plain.append(contentsOf: s.decomposedStringWithCanonicalMapping.unicodeScalars
            .filter { !(0x300...0x36F).contains($0.value) })
        return String(plain).lowercased()
            .split { !($0.isASCII && ($0.isLetter || $0.isNumber)) }.joined(separator: " ")
    }

    private static func levenshtein(_ a: [Character], _ b: [Character]) -> Int {
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var prev = Array(0...b.count), curr = prev
        for i in 1...a.count {
            curr[0] = i
            for j in 1...b.count {
                curr[j] = min(curr[j - 1] + 1, prev[j] + 1, prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            }
            swap(&prev, &curr)
        }
        return prev[b.count]
    }

    /// 0 to 1: the better of word overlap and edit distance on the joined words.
    public static func similarityScore(_ a: String, _ b: String) -> Double {
        let ta = normalizeForMatch(a).split(separator: " "), tb = normalizeForMatch(b).split(separator: " ")
        let sa = Set(ta), sb = Set(tb)
        let dice = ta.isEmpty || tb.isEmpty ? 0 : 2 * Double(sa.intersection(sb).count) / Double(sa.count + sb.count)
        let x = Array(ta.joined()), y = Array(tb.joined()), longest = max(x.count, y.count)
        let ratio = longest == 0 ? 1 : 1 - Double(levenshtein(x, y)) / Double(longest)
        return max(dice, ratio)
    }

    public struct Suggestion: Sendable, Hashable {
        public let person: Person
        public let score: Double
        public init(person: Person, score: Double) { self.person = person; self.score = score }
    }

    public static func suggestMatch(handle: String, displayName: String?, in people: [Person],
                                    threshold: Double = 0.72) -> Suggestion? {
        var best: Suggestion?
        for person in people where !person.archived {
            let name = displayName.flatMap { $0.isEmpty ? nil : similarityScore($0, person.fullName) } ?? 0
            let score = max(similarityScore(handle, person.fullName), name)
            if score >= threshold && score > (best?.score ?? -1) { best = Suggestion(person: person, score: score) }
        }
        return best
    }
    public static func suggestMatch(_ follow: InstagramFollow, in people: [Person]) -> Suggestion? {
        suggestMatch(handle: follow.handle, displayName: follow.displayName, in: people)
    }

    public struct Match: Sendable, Hashable {
        public let follow: InstagramFollow
        public let person: Person
        public let score: Double
        public init(follow: InstagramFollow, person: Person, score: Double) {
            self.follow = follow; self.person = person; self.score = score
        }
    }

    /// The confirm dialog's summary of proposed links.
    public static func describeMatchBatch(_ matches: [Match], maxLines: Int = 15) -> String {
        var lines = matches.prefix(maxLines).map {
            "@\($0.follow.handle) → \($0.person.fullName) (\(jsRound($0.score * 100))% match)"
        }
        if matches.count > maxLines { lines.append("…and \(matches.count - maxLines) more") }
        return lines.joined(separator: "\n")
    }
}
