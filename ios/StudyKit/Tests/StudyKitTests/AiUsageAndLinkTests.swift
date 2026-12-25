import Testing
@testable import StudyKit

struct AiUsageTests {
    private func row(_ feature: String, _ day: String, _ cost: Double) -> AiUsageRow {
        AiUsageRow(day: day, estCostUsd: cost, feature: feature)
    }
    @Test func budgets() {
        #expect(AiUsageLogic.budget(for: "bb_classify") == .init(scope: .bb, cap: 80))
        #expect(AiUsageLogic.budget(for: "search") == .init(scope: .shared, cap: 200))
        #expect(AiUsageLogic.featureLabel("brain_dump") == "Capture / brain dump")
        #expect(AiUsageLogic.featureLabel("new_thing") == "new_thing")
    }
    @Test func pageTotals() {
        let rows = [row("search", "2026-12-24", 0.001), row("brain_dump", "2026-12-24", 0.002),
                    row("brain_dump", "2026-12-23", 0.002), row("bb_classify", "2026-12-24", 0.003)]
        let s = AiUsageLogic.summary(rows, now: at("2026-12-24T12:00:00Z"))
        #expect(s.todayCount == 2 && s.ringPercent == 1)
        #expect(abs(s.totalCostUsd - 0.008) < 1e-9)
        #expect(s.byFeature.map(\.feature) == ["brain_dump", "search", "bb_classify"])
        #expect(s.byFeature[0].count == 2)
    }
}

struct LinkLogicTests {
    @Test func normalize() {
        #expect(LinkLogic.normalize("example.com/a") == "https://example.com/a")
        #expect(LinkLogic.normalize("HTTP://Example.com") == "http://example.com/")
        #expect(LinkLogic.normalize("  ") == nil)
        #expect(LinkLogic.normalize("not a url") == nil)
    }
    @Test func keys() {
        #expect(LinkLogic.urlKey("https://www.Example.com/docs/") == LinkLogic.urlKey("http://example.com/docs#intro"))
        #expect(LinkLogic.urlKey("https://a.com/p?id=1") != LinkLogic.urlKey("https://a.com/p?id=2"))
        #expect(LinkLogic.urlKey("https://a.com:443/x") == "a.com/x")
        #expect(LinkLogic.urlKey("https://a.com:8080/x?") == "a.com:8080/x")
    }
    @Test func duplicates() {
        let items = [(id: "1", url: "https://canvas.ac.uk/")]
        #expect(LinkLogic.findDuplicate(items, "canvas.ac.uk") { $0.url }?.id == "1")
        #expect(LinkLogic.findDuplicate(items, "moodle.ac.uk") { $0.url } == nil)
    }
    @Test(arguments: ["https://durham.rl.talis.com/items/1", "durham.rl.talis.com/items/1", "www.bbc.co.uk"])
    func links(_ text: String) { #expect(LinkLogic.looksLikeUrl(text)) }
    @Test(arguments: ["Read Harvey ch. 2", "ch.2", "Revise", ""])
    func words(_ text: String) { #expect(!LinkLogic.looksLikeUrl(text)) }
    @Test func domain() {
        #expect(LinkLogic.domainOf("https://www.bbc.co.uk/news") == "bbc.co.uk")
        #expect(LinkLogic.domainOf("nonsense") == "nonsense")
    }
}
