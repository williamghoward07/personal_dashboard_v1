import Foundation

/// Bible study: references only, never scripture text, never AI (lib/bible).
public enum BibleLogic {
    public struct Book: Sendable, Hashable, Identifiable {
        public enum Testament: String, Sendable, Hashable { case old, new }
        public var name: String
        public var order: Int
        public var testament: Testament
        public var id: String { name }
        public init(name: String, order: Int, testament: Testament) { self.name = name; self.order = order; self.testament = testament }
    }

    private static let names = [
        "Genesis", "Exodus", "Leviticus", "Numbers", "Deuteronomy", "Joshua", "Judges", "Ruth", "1 Samuel", "2 Samuel",
        "1 Kings", "2 Kings", "1 Chronicles", "2 Chronicles", "Ezra", "Nehemiah", "Esther", "Job", "Psalms", "Proverbs",
        "Ecclesiastes", "Song of Solomon", "Isaiah", "Jeremiah", "Lamentations", "Ezekiel", "Daniel", "Hosea", "Joel",
        "Amos", "Obadiah", "Jonah", "Micah", "Nahum", "Habakkuk", "Zephaniah", "Haggai", "Zechariah", "Malachi", "Matthew",
        "Mark", "Luke", "John", "Acts", "Romans", "1 Corinthians", "2 Corinthians", "Galatians", "Ephesians", "Philippians",
        "Colossians", "1 Thessalonians", "2 Thessalonians", "1 Timothy", "2 Timothy", "Titus", "Philemon", "Hebrews",
        "James", "1 Peter", "2 Peter", "1 John", "2 John", "3 John", "Jude", "Revelation"
    ]

    /// In Bible order; matches the database's `book` constraint.
    public static let books: [Book] = names.enumerated().map {
        Book(name: $0.element, order: $0.offset + 1, testament: $0.offset < 39 ? .old : .new)
    }
    public static func isValidBookName(_ name: String) -> Bool { names.contains(name) }
    public static func bookOrder(of name: String) -> Int? { names.firstIndex(of: name).map { $0 + 1 } }

    /// "Romans 8:1-17", "John 3:16", or "Psalms 23" for a whole chapter.
    public static func formatReference(book: String, chapter: Int, verseStart: Int?, verseEnd: Int?) -> String {
        let base = "\(book) \(chapter)"
        guard let verseStart else { return base }
        guard let verseEnd, verseEnd != verseStart else { return "\(base):\(verseStart)" }
        return "\(base):\(verseStart)-\(verseEnd)"
    }
    public static func formatReference(_ p: BiblePassage) -> String {
        formatReference(book: p.book, chapter: p.chapter, verseStart: p.verseStart, verseEnd: p.verseEnd)
    }

    // MARK: Prompt

    public static let defaultNote = "Help me understand this passage."

    /// Copied to the clipboard for a separate Claude Project; nothing here calls an AI.
    public static func buildPrompt(reference: String, note: String) -> String {
        [
            "I'm reading \(reference) and could use help understanding it.",
            "",
            "What I'm finding confusing or want to dig into: \(note)",
            "",
            "Help me understand the passage in context — what it meant to its original audience, and what it might mean for me now. Ask me questions rather than just explaining, where that would help me think it through myself.",
        ].joined(separator: "\n")
    }
    /// What "Copy prompt" copies: a blank note gets the default.
    public static func prompt(for reference: String, note: String) -> String {
        buildPrompt(reference: reference, note: note.jsTrimmed.isEmpty ? defaultNote : note.jsTrimmed)
    }

    // MARK: Study progress

    public struct Progress: Sendable, Hashable {
        public var done, total: Int
        public init(done: Int, total: Int) { self.done = done; self.total = total }
    }
    public static func sessions(of studyId: String, in sessions: [BibleStudySession]) -> [BibleStudySession] {
        sessions.filter { $0.studyId == studyId }.stableSorted { $0.sessionNumber - $1.sessionNumber }
    }
    /// The first session not yet completed. (The web lists them all and picks none.)
    public static func currentSession(_ sessions: [BibleStudySession]) -> BibleStudySession? {
        sessions.stableSorted { $0.sessionNumber - $1.sessionNumber }.first { $0.completedAt == nil }
    }
    public static func progress(_ sessions: [BibleStudySession]) -> Progress {
        Progress(done: sessions.filter { $0.completedAt != nil }.count, total: sessions.count)
    }
    public static func answered(_ questions: [BibleSessionQuestion]) -> Progress {
        Progress(done: questions.filter { $0.answeredAt != nil }.count, total: questions.count)
    }

    // MARK: Import

    public static let invalidJSONMessage = "That's not valid JSON — check for a missing bracket or comma."
    public static let activeStudyExistsMessage = "You already have an active study. Complete or archive it before starting a new one."

    public struct ImportError: LocalizedError, Sendable, Hashable {
        public let message: String
        public init(_ message: String) { self.message = message }
        public var errorDescription: String? { message }
    }

    /// The `p_study` argument of `import_bible_study`. As tolerant as the web's form, which only
    /// needs valid JSON; the question count is checked here with the database's own message.
    public static func parseImport(_ text: String) throws -> JSONValue {
        guard let study = try? JSONDecoder().decode(JSONValue.self, from: Data(text.utf8)) else { throw ImportError(invalidJSONMessage) }
        for (index, session) in (study["sessions"].array ?? []).enumerated() {
            if let count = session["questions"].array?.count, count < 2 || count > 4 {
                throw ImportError("Session \(index + 1) has \(count) questions; must be 2-4")
            }
        }
        return study
    }
}
