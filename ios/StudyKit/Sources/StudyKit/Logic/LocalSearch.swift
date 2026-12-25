import Foundation

/// What offline Find looks through.
public struct SearchCorpus: Sendable {
    public var people: [Person]
    public var courseworkTasks: [CourseworkTask]
    public var todos: [Todo]
    public var transactions: [MoneyTransaction]
    public var habits: [Habit]
    public var prompts: [Prompt]
    public var perplexityLinks: [PerplexityLink]
    public init(people: [Person] = [], courseworkTasks: [CourseworkTask] = [], todos: [Todo] = [],
                transactions: [MoneyTransaction] = [], habits: [Habit] = [], prompts: [Prompt] = [],
                perplexityLinks: [PerplexityLink] = []) {
        self.people = people; self.courseworkTasks = courseworkTasks; self.todos = todos
        self.transactions = transactions; self.habits = habits; self.prompts = prompts
        self.perplexityLinks = perplexityLinks
    }
}

/// Find mode of app/api/search/route.ts over rows already on the device, with the local parser.
public enum LocalSearch {
    public static let resultsPerModule = 5
    static let candidatesPerModule = 25
    private static let finishedTaskStatus: Set<String> = ["done", "submitted"]

    public static func run(query: String, in corpus: SearchCorpus, now: Date) -> [SearchResult] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.isEmpty { return [] }
        let found = LocalQuery.extraction(query)
        let keywords = found.keywords, window = found.timeWindow?.resolve(now: now)
        if keywords.isEmpty && found.targetModules.isEmpty && window == nil { return [] }
        // With a window and no named module, only modules with a day column make sense.
        let modules = !found.targetModules.isEmpty ? found.targetModules
            : window != nil ? [.tasks, .todos, .transactions] : SearchModule.allCases

        func matches(_ fields: [String?]) -> Bool {
            keywords.isEmpty || fields.contains { field in
                field.map { text in keywords.contains { text.range(of: $0, options: .caseInsensitive) != nil } } ?? false
            }
        }
        func inWindow(_ day: String?) -> Bool {
            guard let window else { return true }
            guard let day else { return false }
            return day >= window.startDateKey && day < window.endDateKey
        }
        var ranked: [SearchRank.Ranked] = []
        // The route filters, orders, takes a pool of 25, then ranks.
        func add<Row>(_ rows: [Row], order: (Row, Row) -> Int, _ candidate: (Row) -> SearchRank.Candidate) {
            let pool = rows.stableSorted(order).prefix(candidatesPerModule).map(candidate)
            ranked += SearchRank.rankScored(pool, keywords: keywords, now: now, limit: resultsPerModule)
        }
        func present(_ values: [String?]) -> [String] { values.compactMap { $0 }.filter { !$0.isEmpty } }
        /// Nulls last in either direction, as the task and todo queries need.
        func byDay(_ a: String?, _ b: String?, ascending: Bool) -> Int {
            switch (a, b) {
            case (nil, nil): 0
            case (nil, _): 1
            case (_, nil): -1
            case (let a?, let b?): ascending ? compare(a, b) : compare(b, a)
            }
        }

        if modules.contains(.people) {
            add(corpus.people.filter {
                !$0.archived && matches([$0.fullName, $0.company, $0.email, $0.notes, $0.jobTitle, $0.howWeMet])
            }, order: { compare($1.updatedAt, $0.updatedAt) }) { p in
                SearchRank.Candidate(
                    item: SearchResult(module: .people, id: p.id, title: p.fullName, subtitle: p.company ?? p.email),
                    primary: p.fullName,
                    secondary: present([p.company, p.email, p.jobTitle, p.howWeMet, p.notes]), date: p.updatedAt)
            }
        }
        if modules.contains(.tasks) {
            add(corpus.courseworkTasks.filter { inWindow($0.dueDate) && matches([$0.title, $0.notes, $0.details]) },
                order: { byDay($0.dueDate, $1.dueDate, ascending: window != nil) }) { t in
                let title = t.title ?? "", sub = present([t.status, t.dueDate]).joined(separator: " · ")
                return SearchRank.Candidate(
                    item: SearchResult(module: .tasks, id: t.id, title: title, subtitle: sub.isEmpty ? nil : sub),
                    primary: title, secondary: present([t.notes, t.details]), date: t.dueDate ?? t.createdAt,
                    inactive: finishedTaskStatus.contains(
                        (t.status ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()))
            }
        }
        if modules.contains(.todos) {
            add(corpus.todos.filter { inWindow($0.dueDate) && matches([$0.title, $0.notes]) },
                order: { window != nil ? byDay($0.dueDate, $1.dueDate, ascending: true) : compare($1.createdAt, $0.createdAt) }) { t in
                let done = t.completedAt != nil, due = t.dueDate.map { "Due \($0)" }
                return SearchRank.Candidate(
                    item: SearchResult(module: .todos, id: t.id, title: t.title,
                                       subtitle: done ? present(["Done", due]).joined(separator: " · ") : due),
                    primary: t.title, secondary: present([t.notes]), date: t.dueDate ?? t.createdAt, inactive: done)
            }
        }
        if modules.contains(.transactions) {
            add(corpus.transactions.filter { inWindow($0.date) && matches([$0.category, $0.details, $0.merchantName]) },
                order: { compare($1.date, $0.date) }) { t in
                let title = present([t.details, t.merchantName]).first ?? t.category
                let amount = "\(t.type == "income" ? "+" : "-")\(MoneyLogic.formatPounds(MoneyLogic.minorUnits(t)))"
                return SearchRank.Candidate(
                    item: SearchResult(module: .transactions, id: t.id, title: title, subtitle: "\(amount) · \(t.date)"),
                    primary: title, secondary: present([t.details, t.merchantName, t.category]), date: t.date)
            }
        }
        if modules.contains(.habits) {
            add(corpus.habits.filter { matches([$0.name, $0.details]) },
                order: { compare($0.sortOrder, $1.sortOrder) }) { h in
                SearchRank.Candidate(
                    item: SearchResult(module: .habits, id: h.id, title: h.name,
                                       subtitle: h.widget == "health" ? "Health" : "Habits"),
                    primary: h.name, secondary: present([h.details]), date: h.createdAt, inactive: !h.isActive)
            }
        }
        if modules.contains(.prompts) {
            add(corpus.prompts.filter { matches([$0.title, $0.prompt]) },
                order: { compare($1.createdAt, $0.createdAt) }) { p in
                SearchRank.Candidate(item: SearchResult(module: .prompts, id: p.id, title: p.title, subtitle: "Prompt"),
                                     primary: p.title, secondary: present([p.prompt]), date: p.createdAt)
            }
            add(corpus.perplexityLinks.filter { matches([$0.title, $0.url]) },
                order: { compare($1.createdAt, $0.createdAt) }) { l in
                SearchRank.Candidate(item: SearchResult(module: .prompts, id: l.id, title: l.title, subtitle: l.url),
                                     primary: l.title, secondary: present([l.url]), date: l.createdAt)
            }
        }
        return ranked.stableSorted { compare($1.score, $0.score) }.map(\.item)
    }
}
