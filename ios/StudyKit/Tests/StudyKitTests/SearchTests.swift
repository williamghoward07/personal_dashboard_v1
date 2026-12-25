import Foundation
import Testing
@testable import StudyKit

struct QueryRoutingTests {
    private func auto(_ q: String) -> QueryRouting.Mode { QueryRouting.resolve(.auto, q) }

    @Test(arguments: ["how much did I spend on food", "who did I meet at church?", "is my essay due tomorrow",
                      "can you add milk?", "who did I meet on friday", "where we sat"])
    func asks(_ q: String) { #expect(auto(q) == .ask) }

    @Test(arguments: ["add essay plan due friday", "remind me to call mum", "please book the dentist",
                      "can you add milk to my list", "met Sam at church, he studies law", "do laundry tomorrow",
                      "dentist 3pm", "essay plan\ncall mum", "essay plan; call mum", "dentist friday",
                      "essay plan by fri", "dentist fri", "rugby by sat", "need to email Sam", "don't forget passport",
                      "gym today", "haircut in 2 weeks", "call back next month", "revise statistics"])
    func captures(_ q: String) { #expect(auto(q) == .capture) }

    @Test(arguments: ["Sam", "todos", "geography dissertation", "newcastle trip", "the sun", "sunday service notes",
                      "reading list", "notebook", "ordering system"])
    func finds(_ q: String) { #expect(auto(q) == .find) }

    @Test func heuristics() {
        #expect(QueryRouting.looksLikeCommand("read"))
        #expect(!QueryRouting.looksLikeCommand("reading list"))
        #expect(QueryRouting.resolve(.find, "add milk") == .find)
        #expect(QueryRouting.resolve(.ask, "Sam") == .ask)
        #expect(QueryRouting.resolve(.capture, "what is this?") == .capture)
        #expect(QueryRouting.isQuestion("what is due") && QueryRouting.isQuestion("essay?"))
        #expect(!QueryRouting.isQuestion("essay") && !QueryRouting.isQuestion("   "))
        #expect(QueryRouting.looksLikeCommand("add"))
        #expect(!QueryRouting.looksLikeCommand("when is it due") && !QueryRouting.looksLikeCommand(""))
    }
}

struct LocalQueryTests {
    @Test func tokenise() {
        #expect(LocalQuery.tokenise("The Essay on Rivers") == ["essay", "river"])
        #expect(LocalQuery.tokenise("a x Sam") == ["sam"])
        #expect(LocalQuery.tokenise("essays") == ["essay"])
        #expect(LocalQuery.tokenise("glass") == ["glass"])
        #expect(LocalQuery.tokenise("bus") == ["bus"])
        #expect(LocalQuery.tokenise("food, food; Food!") == ["food"])
        #expect(LocalQuery.tokenise("aa bb cc dd ee ff gg").count == 5)
        #expect(LocalQuery.tokenise("show me all of the").isEmpty)
        #expect(LocalQuery.tokenise("who did I meet at church") == ["meet", "church"])
    }
    @Test func fastPath() {
        #expect(LocalQuery.fastPath("todos") == .init(targetModules: [.todos]))
        #expect(LocalQuery.fastPath("money spent on food") == .init(keywords: ["food"], targetModules: [.transactions]))
        #expect(LocalQuery.fastPath("money spent on food this month")
                == .init(keywords: ["food"], targetModules: [.transactions], timeWindow: .thisMonth))
        #expect(LocalQuery.fastPath("todos this week") == .init(targetModules: [.todos], timeWindow: .thisWeek))
        #expect(LocalQuery.fastPath("this week") == .init(timeWindow: .thisWeek))
        #expect(LocalQuery.fastPath("Sam") == nil && LocalQuery.fastPath("  ") == nil)
    }
    @Test func extraction() {
        #expect(LocalQuery.extraction("how much did I spend on food this month")
                == .init(keywords: ["food"], timeWindow: .thisMonth))
        #expect(LocalQuery.extraction("habits").targetModules == [.habits])
        #expect(LocalQuery.extraction("food last month") == .init(keywords: ["food"], timeWindow: .lastMonth))
        #expect(LocalQuery.extraction("essay due") == .init(keywords: ["essay"]))
        #expect(LocalQuery.extraction("geography dissertation") == .init(keywords: ["geography", "dissertation"]))
    }
    @Test(arguments: ["Sam", "geography dissertation", "tesco", "food last month", "this week", "geography essay last week"])
    func skipsAI(_ q: String) { #expect(LocalQuery.canSkipAI(q)) }
    @Test(arguments: ["what did I spend", "anything?", "essay plan for geography lecture", "essay 2", ""])
    func keepsAI(_ q: String) { #expect(!LocalQuery.canSkipAI(q)) }
}

struct TimeWindowTests {
    @Test(arguments: [
        ("spend today", TimeWindow.today), ("plans tonight", .today), ("spend yesterday", .yesterday),
        ("due tomorrow", .tomorrow), ("essays this week", .thisWeek), ("food last week", .lastWeek),
        ("deadlines next week", .nextWeek), ("food this month", .thisMonth), ("food last month", .lastMonth),
        ("spend this year", .thisYear), ("spend last 7 days", .last7Days), ("spend past 7 days", .last7Days),
        ("spend past week", .last7Days), ("spend last 30 days", .last30Days), ("spend past month", .last30Days),
        ("due next 7 days", .next7Days), ("due coming week", .next7Days),
    ])
    func phrases(_ query: String, _ window: TimeWindow) { #expect(TimeWindow.parse(query).window == window) }

    @Test func cleansTheRest() {
        var r = TimeWindow.parse("Food  LAST   Month please")
        #expect(r.window == .lastMonth && r.rest == "Food please")
        r = TimeWindow.parse("this week")
        #expect(r.window == .thisWeek && r.rest == "")
        r = TimeWindow.parse("todayish stuff")
        #expect(r.window == nil && r.rest == "todayish stuff")
        #expect(TimeWindow.parse("due tomorrow or today").window == .tomorrow)
        #expect(TimeWindow.parse("geography essay").rest == "geography essay")
    }

    let wed = at("2026-11-18T12:00:00Z")
    private func keys(_ w: TimeWindow, _ now: Date) -> [String] {
        let r = w.resolve(now: now)
        return [r.startDateKey, r.endDateKey]
    }
    @Test func ranges() {
        for w in TimeWindow.allCases { #expect(w.resolve(now: wed).window == w) }
        #expect(keys(.today, wed) == ["2026-11-18", "2026-11-19"])
        #expect(keys(.yesterday, wed) == ["2026-11-17", "2026-11-18"])
        #expect(keys(.tomorrow, wed) == ["2026-11-19", "2026-11-20"])
        #expect(keys(.thisWeek, wed) == ["2026-11-16", "2026-11-23"])
        #expect(keys(.lastWeek, wed) == ["2026-11-09", "2026-11-16"])
        #expect(keys(.nextWeek, wed) == ["2026-11-23", "2026-11-30"])
        #expect(keys(.thisWeek, at("2026-11-22T12:00:00Z"))[0] == "2026-11-16")
        #expect(keys(.thisWeek, at("2026-11-16T09:00:00Z"))[0] == "2026-11-16")
        #expect(keys(.thisMonth, wed) == ["2026-11-01", "2026-12-01"])
        #expect(keys(.lastMonth, wed) == ["2026-10-01", "2026-11-01"])
        #expect(keys(.last7Days, at("2026-03-03T12:00:00Z")) == ["2026-02-25", "2026-03-04"])
        #expect(keys(.lastMonth, at("2027-01-15T12:00:00Z")) == ["2026-12-01", "2027-01-01"])
        #expect(keys(.thisYear, wed) == ["2026-01-01", "2027-01-01"])
        #expect(keys(.last7Days, wed) == ["2026-11-12", "2026-11-19"])
        #expect(keys(.last30Days, wed) == ["2026-10-20", "2026-11-19"])
        #expect(keys(.next7Days, wed) == ["2026-11-18", "2026-11-25"])
        #expect(keys(.today, at("2026-07-14T23:30:00Z")) == ["2026-07-15", "2026-07-16"])
        #expect(keys(.thisMonth, at("2026-07-14T23:30:00Z"))[0] == "2026-07-01")
    }
    @Test func labels() {
        #expect(TimeWindow.thisMonth.resolve(now: wed).label == "this month (1–30 Nov 2026)")
        #expect(TimeWindow.thisWeek.resolve(now: wed).label == "this week (16–22 Nov 2026)")
        #expect(TimeWindow.today.resolve(now: wed).label == "today (18 Nov 2026)")
        #expect(TimeWindow.last7Days.resolve(now: at("2026-03-03T12:00:00Z")).label == "last 7 days (25 Feb – 3 Mar 2026)")
        #expect(TimeWindow.lastMonth.resolve(now: at("2027-01-15T12:00:00Z")).label == "last month (1–31 Dec 2026)")
        #expect(TimeWindow.thisYear.resolve(now: wed).label == "this year (1 Jan – 31 Dec 2026)")
    }
    @Test func todayLines() {
        #expect(TimeWindow.todayLine(now: at("2026-11-16T10:00:00Z")) == "Today is Monday 16 November 2026 (2026-11-16), Europe/London.")
        #expect(TimeWindow.todayLine(now: at("2026-07-14T23:30:00Z")) == "Today is Wednesday 15 July 2026 (2026-07-15), Europe/London.")
    }
}

struct SearchRankTests {
    let now = at("2026-11-16T12:00:00Z")
    private func cand(_ id: String, _ primary: String, secondary: [String] = [], date: String? = nil,
                      inactive: Bool = false) -> SearchRank.Candidate {
        .init(item: .init(module: .todos, id: id, title: primary), primary: primary, secondary: secondary, date: date,
              inactive: inactive)
    }
    private func ids(_ c: [SearchRank.Candidate], _ kw: [String]) -> [String] {
        SearchRank.rank(c, keywords: kw, now: now, limit: 5).map(\.id)
    }
    @Test func ranking() {
        #expect(ids([cand("one", "tesco run"), cand("both", "tesco food shop")], ["tesco", "food"]) == ["both", "one"])
        #expect(ids([cand("notes", "misc", secondary: ["mentions essay"]), cand("title", "essay plan")], ["essay"])
                == ["title", "notes"])
        #expect(SearchRank.score(cand("a", "the cat sat"), keywords: ["cat"], now: now)
                > SearchRank.score(cand("b", "concatenate"), keywords: ["cat"], now: now))
        #expect(ids([cand("old", "essay", date: "2026-01-01"), cand("new", "essay", date: "2026-11-10")], ["essay"])
                == ["new", "old"])
        #expect(SearchRank.score(cand("n", "x", date: "2026-11-30"), keywords: [], now: now) == 1)
        #expect(SearchRank.score(cand("f", "x", date: "2027-06-01"), keywords: [], now: now) == 0)
        #expect(ids([cand("done", "essay plan", inactive: true), cand("live", "essay notes")], ["essay"]) == ["live", "done"])
        #expect(ids([cand("old", "a", date: "2026-06-01"), cand("doneNew", "b", date: "2026-11-15", inactive: true),
                     cand("new", "c", date: "2026-11-14")], []) == ["new", "old", "doneNew"])
        let scored = SearchRank.rankScored([cand("a", "x"), cand("b", "x y"), cand("c", "z")], keywords: ["x"], now: now, limit: 2)
        #expect(scored.count == 2 && scored[0].score >= scored[1].score)
    }
}

struct SearchFactsTests {
    let month = TimeWindow.thisMonth.resolve(now: at("2026-11-18T12:00:00Z"))
    private func row(pence: Int? = nil, pounds: Double? = nil, type: String = "outgoing", source: String = "manual",
                     status: String? = nil) -> MoneyTransaction {
        .init(amount: pounds, amountMinorUnits: pence, date: "2026-11-02", source: source, type: type, starlingStatus: status)
    }
    @Test func transactionFacts() {
        #expect(SearchFacts.transactionFacts([row(pence: 1250), row(pounds: 70.1), row(pence: 1)], keywords: ["food"], window: month)
                == ["Spending matching 'food' in this month (1–30 Nov 2026): £82.61 across 3 transactions."])
        #expect(SearchFacts.transactionFacts([row(pence: 500), row(pence: 20000, type: "income")], keywords: [], window: month)
                == ["Spending in this month (1–30 Nov 2026): £5.00 across 1 transaction.",
                    "Income in this month (1–30 Nov 2026): £200.00 across 1 transaction."])
        #expect(SearchFacts.transactionFacts([row(pence: 500, source: "starling", status: "DECLINED"),
                                              row(pence: 300, source: "starling", status: "SETTLED")],
                                             keywords: ["food"], window: nil)
                == ["Spending matching 'food': £3.00 across 1 transaction."])
        #expect(SearchFacts.transactionFacts([row(pence: 100)], keywords: ["a", "b"], window: nil, capped: true)
                == ["Spending matching 'a' or 'b': at least £1.00 across at least 1 transaction."])
        #expect(SearchFacts.transactionFacts([], keywords: ["food"], window: month)
                == ["No transactions found matching 'food' in this month (1–30 Nov 2026)."])
    }
    @Test func dueCounts() {
        let week = TimeWindow.thisWeek.resolve(now: at("2026-11-18T12:00:00Z"))
        #expect(SearchFacts.dueCountFact(.todo, openCount: 3, keywords: [], window: week)
                == "3 open todos due in this week (16–22 Nov 2026).")
        #expect(SearchFacts.dueCountFact(.task, openCount: 1, keywords: ["essay"], window: week)
                == "1 open task matching 'essay' due in this week (16–22 Nov 2026).")
        #expect(SearchFacts.dueCountFact(.todo, openCount: 25, keywords: [], window: week, capped: true)
                == "At least 25 open todos due in this week (16–22 Nov 2026).")
    }
}

struct LocalSearchTests {
    let now = at("2026-11-18T12:00:00Z")
    let corpus = SearchCorpus(
        people: [Person(id: "p1", company: "Rivers Ltd", fullName: "Sam Kim", updatedAt: "2026-11-01T00:00:00Z"),
                 Person(id: "p2", archived: true, fullName: "Old Rivers", updatedAt: "2026-11-01T00:00:00Z")],
        courseworkTasks: [CourseworkTask(id: "c1", dueDate: "2026-11-20", status: "Submitted", title: "River essay"),
                          CourseworkTask(id: "c2", dueDate: "2027-01-20", title: "Glacier essay")],
        todos: [Todo(id: "t1", dueDate: "2026-11-19", title: "Draft rivers essay", createdAt: "2026-11-10T00:00:00Z"),
                Todo(id: "t2", completedAt: "2026-11-10T00:00:00Z", dueDate: "2026-11-17", title: "River walk",
                     createdAt: "2026-11-09T00:00:00Z")],
        transactions: [MoneyTransaction(id: "m1", amountMinorUnits: 450, category: "Food", date: "2026-11-02",
                                        details: "", merchantName: "River Cafe", type: "outgoing")],
        habits: [Habit(id: "h1", isActive: true, name: "River swim", widget: "health")],
        prompts: [Prompt(id: "q1", prompt: "Explain rivers", title: "Study")],
        perplexityLinks: [PerplexityLink(id: "l1", title: "Deltas", url: "https://example.com/river")])

    private func run(_ q: String) -> [SearchResult] { LocalSearch.run(query: q, in: corpus, now: now) }

    @Test func searchesEveryModule() {
        let r = run("rivers")
        #expect(Set(r.map(\.id)) == ["p1", "c1", "t1", "t2", "m1", "h1", "q1", "l1"])
        #expect(r.first { $0.id == "p1" }?.subtitle == "Rivers Ltd")
        #expect(r.first { $0.id == "c1" }?.subtitle == "Submitted · 2026-11-20")
        #expect(r.first { $0.id == "t1" }?.subtitle == "Due 2026-11-19")
        #expect(r.first { $0.id == "t2" }?.subtitle == "Done · Due 2026-11-17")
        #expect(r.first { $0.id == "m1" } == .init(module: .transactions, id: "m1", title: "River Cafe", subtitle: "-£4.50 · 2026-11-02"))
        #expect(r.first { $0.id == "h1" }?.subtitle == "Health")
        #expect(r.first { $0.id == "q1" }?.subtitle == "Prompt")
        #expect(r.first { $0.id == "l1" }?.module == .prompts)
        // Title matches lead; finished ones sink.
        #expect(r.first?.id == "t1")
    }
    @Test func moduleAndWindow() {
        #expect(run("todos").map(\.id) == ["t1", "t2"])
        #expect(Set(run("this week").map(\.id)) == ["t1", "c1", "t2"])
        #expect(run("essay next 7 days").map(\.module).allSatisfy { $0 == .tasks || $0 == .todos })
        #expect(run("money last month").isEmpty)
        #expect(run("   ").isEmpty && run("the of").isEmpty)
    }
    @Test func capsPerModule() {
        let many = SearchCorpus(todos: (0..<30).map { Todo(id: "\($0)", title: "essay", createdAt: "2026-11-01T00:00:00Z") },
                                prompts: (0..<8).map { Prompt(id: "q\($0)", title: "essay") },
                                perplexityLinks: (0..<8).map { PerplexityLink(id: "l\($0)", title: "essay") })
        let r = LocalSearch.run(query: "essay", in: many, now: now)
        #expect(r.count { $0.module == .todos } == 5)
        #expect(r.count { $0.module == .prompts } == 10)
    }
}
