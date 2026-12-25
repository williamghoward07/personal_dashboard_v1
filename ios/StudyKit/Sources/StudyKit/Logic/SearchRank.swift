import Foundation

public struct SearchResult: Codable, Sendable, Hashable, Identifiable {
    public var module: SearchModule
    public var id: String
    public var title: String
    public var subtitle: String?
    public init(module: SearchModule, id: String, title: String, subtitle: String? = nil) {
        self.module = module; self.id = id; self.title = title; self.subtitle = subtitle
    }
}

/// Which few results to show (lib/search/rank.ts).
public enum SearchRank {
    public struct Candidate: Sendable, Hashable {
        public var item: SearchResult
        /// The title or name.
        public var primary: String
        /// The other searched fields.
        public var secondary: [String]
        /// ISO day or timestamp used for recency.
        public var date: String?
        /// Completed or archived: ranked below live items.
        public var inactive: Bool
        public init(item: SearchResult, primary: String, secondary: [String] = [], date: String? = nil, inactive: Bool = false) {
            self.item = item; self.primary = primary; self.secondary = secondary; self.date = date; self.inactive = inactive
        }
    }

    public struct Ranked: Sendable, Hashable {
        public let item: SearchResult
        public let score: Double
        public init(item: SearchResult, score: Double) { self.item = item; self.score = score }
    }

    /// 1 for today or up to 30 days ahead, falling to 0 at 90 days ago.
    private static func recency(_ date: String?, _ now: Date) -> Double {
        guard let t = Instant.parse(date) else { return 0 }
        let age = now.timeIntervalSince(t) / 86_400
        if age < -30 { return 0 }
        return age <= 0 ? 1 : max(0, 1 - age / 90)
    }

    private static func atWordBoundary(_ text: String, _ kw: String) -> Bool {
        var from = text.startIndex
        while let r = text.range(of: kw, options: .literal, range: from..<text.endIndex) {
            if r.lowerBound == text.startIndex
                || !LocalQuery.isLetterOrNumber(text.unicodeScalars[text.unicodeScalars.index(before: r.lowerBound)]) {
                return true
            }
            from = text.unicodeScalars.index(after: r.lowerBound)
        }
        return false
    }

    public static func score(_ c: Candidate, keywords: [String], now: Date) -> Double {
        var score = 0.0, matched = 0
        let primary = c.primary.lowercased(), secondary = c.secondary.map { $0.lowercased() }
        let live = keywords.map { $0.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        for kw in live {
            if primary.contains(kw) {
                score += 3
                if atWordBoundary(primary, kw) { score += 1 }
                matched += 1
            } else if secondary.contains(where: { $0.contains(kw) }) {
                score += 1
                matched += 1
            }
        }
        if !live.isEmpty && matched == live.count { score += 2 }
        score += recency(c.date, now)
        if c.inactive { score -= 2 }
        return score
    }

    /// The top `limit`, best first.
    public static func rankScored(_ candidates: [Candidate], keywords: [String], now: Date, limit: Int) -> [Ranked] {
        let hasKeywords = keywords.contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        return candidates.map { c in
            // Browse-all: recency only, inactive last.
            let s = hasKeywords ? score(c, keywords: keywords, now: now) : recency(c.date, now) - (c.inactive ? 2 : 0)
            return (c: c, score: s, date: Instant.parse(c.date) ?? .distantPast)
        }
        .stableSorted { a, b in
            let c = compare(b.score, a.score)
            return c == 0 ? compare(b.date, a.date) : c
        }
        .prefix(limit)
        .map { Ranked(item: $0.c.item, score: $0.score) }
    }

    public static func rank(_ candidates: [Candidate], keywords: [String], now: Date, limit: Int) -> [SearchResult] {
        rankScored(candidates, keywords: keywords, now: now, limit: limit).map(\.item)
    }
}

/// Exact figures for Ask, so the model never adds anything up (lib/search/facts.ts).
public enum SearchFacts {
    public enum Noun: String, Sendable { case todo, task }

    private static func matching(_ keywords: [String]) -> String {
        keywords.isEmpty ? "" : " matching \(keywords.map { "'\($0)'" }.joined(separator: " or "))"
    }
    private static func within(_ window: TimeWindow.Resolved?) -> String { window.map { " in \($0.label)" } ?? "" }
    private static func plural(_ n: Int, _ word: String) -> String { "\(n) \(word)\(n == 1 ? "" : "s")" }

    /// Spending and income totals. `capped` means the figures are lower bounds.
    public static func transactionFacts(_ rows: [MoneyTransaction], keywords: [String], window: TimeWindow.Resolved?,
                                        capped: Bool = false) -> [String] {
        var spent = 0, spentCount = 0, income = 0, incomeCount = 0
        for row in MoneyLogic.successful(rows) {
            if row.type == "income" { income += MoneyLogic.minorUnits(row); incomeCount += 1 }
            else { spent += MoneyLogic.minorUnits(row); spentCount += 1 }
        }
        let scope = matching(keywords) + within(window), atLeast = capped ? "at least " : ""
        if spentCount == 0 && incomeCount == 0 { return ["No transactions found\(scope)."] }
        func total(_ word: String, _ minor: Int, _ count: Int) -> String {
            "\(word)\(scope): \(atLeast)\(MoneyLogic.formatPounds(minor)) across \(atLeast)\(plural(count, "transaction"))."
        }
        var facts = [spentCount > 0 ? total("Spending", spent, spentCount) : "No spending found\(scope)."]
        if incomeCount > 0 { facts.append(total("Income", income, incomeCount)) }
        return facts
    }

    public static func dueCountFact(_ noun: Noun, openCount: Int, keywords: [String], window: TimeWindow.Resolved,
                                    capped: Bool = false) -> String {
        "\(capped ? "At least " : "")\(plural(openCount, "open \(noun.rawValue)"))\(matching(keywords)) due in \(window.label)."
    }
}
