import Foundation

/// Which mode the home query box runs in, decided on the device (lib/search/query-mode.ts).
public enum QueryRouting {
    public enum Mode: String, Sendable, Hashable, CaseIterable { case auto, find, ask, capture }

    private static let questionWords: Set<String> = ["how", "what", "when", "where", "why", "who", "which", "is", "are",
                                                     "does", "do", "did", "can", "should", "was", "were"]
    private static let actionPrefixes = [
        "add", "create", "new", "remind me", "log", "schedule", "book", "buy", "email", "call", "text", "message",
        "finish", "submit", "pay", "met", "todo", "to do", "need to", "i need to", "i have to", "have to",
        "don't forget", "dont forget", "remember to", "must", "gotta", "note", "reply", "send", "pick up", "order",
        "cancel", "renew", "print", "revise", "read",
    ]

    // Weekdays only count after a preposition-ish word or at the end; the trailing form skips
    // short forms that are also words ("the sun", "sat").
    private static let dateHint: String = {
        let weekday = "(mon(day)?|tue(s|sday)?|wed(s|nesday)?|thu(r|rs|rsday)?|fri(day)?|sat(urday)?|sun(day)?)"
        let trailing = "(monday|tue(s|sday)?|wed(s|nesday)|thu(r|rs|rsday)?|fri(day)?|saturday|sunday)"
        return [
            #"\b(due|today|tomorrow|tonight|next week|next month|this (morning|afternoon|evening))\b"#,
            #"\b\d{1,2}(:\d{2})?\s?(am|pm)\b"#,
            #"\bin \d+ (day|days|week|weeks)\b"#,
            #"\b(on|by|this|next|before|until|till) \#(weekday)\b"#,
            #"\s\#(trailing)$"#,
        ].joined(separator: "|")
    }()

    private static func clean(_ query: String) -> String {
        query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
    private static func firstWord(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).first.map(String.init) ?? ""
    }

    /// Reads as a question about the user's own data.
    public static func isQuestion(_ query: String) -> Bool {
        let t = clean(query)
        return !t.isEmpty && (t.hasSuffix("?") || questionWords.contains(firstWord(t)))
    }

    /// Reads as an instruction to add or log something.
    public static func looksLikeCommand(_ query: String) -> Bool {
        let t = clean(query).replacing(/^(please|pls|can you|could you|would you)\s+/, with: "")
        if t.isEmpty { return false }
        if actionPrefixes.contains(where: { t == $0 || t.hasPrefix("\($0) ") }) { return true }
        // "do the laundry" is a command, so "do" doesn't block.
        let first = firstWord(t)
        if first != "do" && questionWords.contains(first) { return false }
        return t.range(of: dateHint, options: .regularExpression) != nil
    }

    /// Never returns `.auto`.
    public static func resolve(_ mode: Mode, _ query: String) -> Mode {
        if mode != .auto { return mode }
        let t = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.hasSuffix("?") { return .ask }
        // Several lines or clauses is a brain dump, not a search.
        if t.contains(where: { $0 == "\n" || $0 == "\r\n" || $0 == ";" }) || looksLikeCommand(t) { return .capture }
        return isQuestion(t) ? .ask : .find
    }
}

public enum SearchModule: String, Codable, Sendable, Hashable, CaseIterable {
    case people, tasks, todos, transactions, habits, prompts
}

/// The no-AI half of Find's query understanding (lib/search/local-query.ts).
public enum LocalQuery {
    public struct Extraction: Sendable, Hashable, Codable {
        public var keywords: [String]
        public var targetModules: [SearchModule]
        public var timeWindow: TimeWindow?
        public init(keywords: [String] = [], targetModules: [SearchModule] = [], timeWindow: TimeWindow? = nil) {
            self.keywords = keywords; self.targetModules = targetModules; self.timeWindow = timeWindow
        }
    }

    public static let moduleAliases: [String: SearchModule] = [
        "people": .people, "contacts": .people,
        "tasks": .tasks, "task": .tasks, "education": .tasks, "module": .tasks, "modules": .tasks,
        "todos": .todos, "todo": .todos,
        "transactions": .transactions, "transaction": .transactions, "money": .transactions, "spending": .transactions,
        "habits": .habits, "habit": .habits,
        "prompts": .prompts, "prompt": .prompts, "research": .prompts,
    ]

    private static let stopwords: Set<String> = [
        "the", "a", "an", "of", "on", "in", "at", "to", "for", "my", "me", "i", "and", "or", "with", "about", "from", "by",
        "did", "do", "does", "is", "are", "was", "were", "all", "any", "show", "find", "search", "list", "get", "spent",
        "spend", "due", "what", "how", "much", "many", "when", "where", "who", "which", "why", "have", "has", "can", "should",
    ]
    private static let maxKeywords = 5

    static func isLetterOrNumber(_ c: Unicode.Scalar) -> Bool {
        switch c.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter,
             .decimalNumber, .letterNumber, .otherNumber: true
        default: false
        }
    }

    /// Lower-case content words: stopwords dropped, naively singularised, five at most.
    public static func tokenise(_ query: String) -> [String] {
        var out: [String] = []
        for raw in query.lowercased().unicodeScalars.split(whereSeparator: { !isLetterOrNumber($0) && $0 != "'" }) {
            var token = String(Substring(raw))
            token = String(token.drop { $0 == "'" })
            while token.hasSuffix("'") { token.removeLast() }
            if token.count < 2 || stopwords.contains(token) { continue }
            // "%essay%" still matches "essays", so stripping a trailing s is safe.
            if token.count > 3 && token.hasSuffix("s") && !token.hasSuffix("ss") { token.removeLast() }
            if !out.contains(token) { out.append(token) }
            if out.count == maxKeywords { break }
        }
        return out
    }

    /// Bare module names or a leading module word, resolved with no AI call.
    public static func fastPath(_ query: String) -> Extraction? {
        let (window, stripped) = TimeWindow.parse(query)
        let trimmed = stripped.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        // Only a time phrase: nothing to match on.
        if trimmed.isEmpty { return window.map { Extraction(timeWindow: $0) } }
        if let module = moduleAliases[trimmed] { return Extraction(targetModules: [module], timeWindow: window) }
        let words = trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
        if words.count > 1, let module = moduleAliases[words[0]] {
            return Extraction(keywords: tokenise(words.dropFirst().joined(separator: " ")), targetModules: [module],
                              timeWindow: window)
        }
        return nil
    }

    /// The extraction with no AI at all, also the fallback when the AI call fails.
    public static func extraction(_ query: String) -> Extraction {
        if let fast = fastPath(query) { return fast }
        let (window, rest) = TimeWindow.parse(query)
        return Extraction(keywords: tokenise(rest), timeWindow: window)
    }

    /// Short, non-question, digit-free queries gain nothing from an AI call.
    public static func canSkipAI(_ query: String) -> Bool {
        let t = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty || QueryRouting.isQuestion(t) || t.contains(/\d/) { return false }
        // Judged on what's left once a time phrase is removed.
        return TimeWindow.parse(t).rest.split(whereSeparator: \.isWhitespace).count <= 3
    }
}
