import Foundation
import Testing
@testable import StudyKit

private let now = at("2026-12-24T12:00:00Z")
private func daysAgo(_ n: Int) -> String { LondonDay.shift(LondonDay.key(now), -n) }
private func account(_ id: String, opening: Int = 0, source: String = "manual", external: String? = nil,
                     pinned: Bool = false, hidden: Bool = false, currency: String = "GBP",
                     created: String = "2026-01-01T00:00:00.000Z") -> Account {
    Account(id: id, currency: currency, externalId: external, isHidden: hidden, isPinned: pinned,
            openingBalanceMinorUnits: opening, source: source, createdAt: created)
}
private func tx(account: String? = nil, _ type: String = "outgoing", pence: Int? = 1000, pounds: Double? = nil,
                date: String = daysAgo(0), category: String = "Other", source: String = "manual",
                status: String? = nil) -> MoneyTransaction {
    MoneyTransaction(accountId: account, amount: pounds, amountMinorUnits: pence, category: category, date: date,
                     source: source, type: type, starlingStatus: status)
}

struct MoneyAccountsTests {
    @Test func openingBalance() {
        #expect(MoneyLogic.computeAccountBalance(account("a1", opening: 5000), []) == .init(minorUnits: 5000, currency: "GBP"))
    }
    @Test func signedSum() {
        let r = MoneyLogic.computeAccountBalance(account("a1", opening: 10000),
                                                 [tx(account: "a1", "income", pence: 2000), tx(account: "a1", pence: 500),
                                                  tx(account: "a2", "income", pence: 999_999)])
        #expect(r.minorUnits == 11500)
    }
    @Test func poundsFallback() {
        let r = MoneyLogic.computeAccountBalance(account("a1"), [tx(account: "a1", "income", pence: nil, pounds: 12.5)])
        #expect(r.minorUnits == 1250)
    }
    @Test func netChangeInPeriod() {
        let ts = [tx(account: "a1", "income", date: daysAgo(1)), tx(account: "a1", pence: 300, date: daysAgo(2)),
                  tx(account: "a1", "income", pence: 999_999, date: daysAgo(30)),
                  tx(account: "a2", "income", pence: 999_999, date: daysAgo(1))]
        #expect(MoneyLogic.accountNetChange(account("a1"), ts, period: .week, now: now) == 700)
    }
    @Test func sorting() {
        let accounts = [account("unpinned-old"), account("pinned-new", pinned: true, created: "2026-02-01T00:00:00.000Z"),
                        account("pinned-old", pinned: true, created: "2026-01-15T00:00:00.000Z"),
                        account("unpinned-new", created: "2026-03-01T00:00:00.000Z")]
        #expect(MoneyLogic.sortAccounts(accounts).map(\.id) == ["pinned-old", "pinned-new", "unpinned-old", "unpinned-new"])
    }
    @Test func overall() {
        #expect(MoneyLogic.computeOverallBalance([.init(minorUnits: 1000), .init(minorUnits: 2500)]) == .init(minorUnits: 3500))
        #expect(MoneyLogic.computeOverallBalance([]) == .init(minorUnits: 0, currency: "GBP"))
        #expect(!MoneyLogic.hasMixedCurrencies([.init(minorUnits: 1), .init(minorUnits: 2)]))
        #expect(MoneyLogic.hasMixedCurrencies([.init(minorUnits: 1), .init(minorUnits: 2, currency: "USD")]))
        #expect(!MoneyLogic.hasMixedCurrencies([]))
    }
    @Test func overallNetChange() {
        let ts = [tx(account: "a1", "income", date: daysAgo(1)), tx(account: "a2", pence: 400, date: daysAgo(1)),
                  tx(account: "a3", "income", pence: 999_999, date: daysAgo(1))]
        #expect(MoneyLogic.overallNetChange([account("a1"), account("a2")], ts, period: .week, now: now) == 600)
        #expect(MoneyLogic.overallNetChange([account("a1")], [tx("income", date: daysAgo(1))], period: .week, now: now) == 0)
    }

    /// The web's headline counts hidden accounts; this one must not.
    @Test func headlineLeavesOutHiddenAccounts() {
        let accounts = [account("a1", opening: 1000), account("secret", opening: 50_000, hidden: true, currency: "USD")]
        let ts = [tx(account: "a1", "income", pence: 200), tx(account: "secret", "income", pence: 9999)]
        let h = MoneyLogic.headline(accounts, ts, live: .unavailable, period: .week, now: now)
        #expect(h.total == .init(minorUnits: 1200))
        #expect(h.accountCount == 1)
        #expect(h.changeMinorUnits == 200)
        #expect(!h.mixedCurrencies && !h.anyUnavailable)
    }
    @Test func liveBalances() {
        let bank = account("s", source: "starling", external: "x")
        let space = StarlingSpaceBalance(externalId: "sp", name: "Rent", minorUnits: 100)
        let live = MoneyLogic.Live.ready([.init(externalId: "x", name: "Main", minorUnits: 700, spaces: [space])])
        #expect(MoneyLogic.resolveAccountBalance(bank, [], live: live) == .amount(.init(minorUnits: 700)))
        #expect(MoneyLogic.resolveAccountBalance(bank, [], live: .loading) == .loading)
        #expect(MoneyLogic.resolveAccountBalance(bank, [], live: .ready([])) == .unavailable)
        #expect(MoneyLogic.resolveAccountSpaces(bank, live: live) == .spaces([space]))
        #expect(MoneyLogic.resolveAccountSpaces(account("m"), live: .unavailable) == .spaces([]))
        let h = MoneyLogic.headline([bank], [], live: .loading, period: .day, now: now)
        #expect(h.anyLoading && h.total.minorUnits == 0)
    }
}

struct MoneyFormattingTests {
    @Test func statuses() {
        let declined = tx(source: "starling", status: "DECLINED"), upcoming = tx(source: "starling", status: "UPCOMING")
        #expect(!MoneyLogic.isSuccessful(declined) && MoneyLogic.isFailedOrZero(declined))
        #expect(!MoneyLogic.isSuccessful(upcoming) && !MoneyLogic.isFailedOrZero(upcoming))
        #expect(MoneyLogic.isSuccessful(tx(status: "DECLINED")))
        #expect(MoneyLogic.forDisplay([declined, upcoming]) == [declined])
    }
    @Test func wording() {
        #expect(MoneyLogic.formatPounds(-5) == "-£0.05")
        #expect(MoneyLogic.formatPounds(8261) == "£82.61")
        #expect(MoneyLogic.formatRelativeTime(nil, now: now) == "never")
        #expect(MoneyLogic.formatRelativeTime("2026-12-24T11:59:50Z", now: now) == "just now")
        #expect(MoneyLogic.formatRelativeTime("2026-12-24T11:15:00Z", now: now) == "45m ago")
        #expect(MoneyLogic.formatRelativeTime("2026-12-24T09:00:00Z", now: now) == "3h ago")
        #expect(MoneyLogic.formatRelativeTime("2026-12-22T12:00:00Z", now: now) == "2d ago")
    }
    @Test func breakdown() {
        let ts = [tx(pence: 500, category: "Food"), tx(pence: 300, category: "Travel"), tx(pence: 100, category: "Fun"),
                  tx(pence: 60, category: "Books"), tx(pence: 40, category: "Gym"), tx("income", category: "Pay"),
                  tx(pence: 9999, date: "2026-11-30"), tx(pence: 9999, source: "starling", status: "DECLINED")]
        let slices = MoneyLogic.spendingBreakdown(ts, now: now)
        #expect(slices.map(\.label) == ["Food", "Travel", "Fun", "Other"])
        #expect(slices.map(\.minorUnits) == [500, 300, 100, 100])
        #expect(slices.map(\.percent) == [50, 30, 10, 10])
        #expect(MoneyLogic.spendingBreakdown([], now: now).isEmpty)
    }
    @Test func apiShapes() throws {
        let json = #"{"accounts":[{"externalId":"a","name":"Main","minorUnits":5,"currency":"GBP","spaces":[{"externalId":"s","name":"Pot","minorUnits":2,"currency":"GBP","spaceType":"spending_space"}]}]}"#
        let r = try JSONDecoder().decode(StarlingBalanceResponse.self, from: Data(json.utf8))
        #expect(r.accounts[0].spaces[0].spaceType == "spending_space")
        let parse = #"{"candidates":[{"raw":"x","date":"2026-01-02","amount":3.5,"type":"outgoing","category":"Other","description":"Shop"}],"originalFilename":"a.pdf"}"#
        #expect(try JSONDecoder().decode(StatementParseResponse.self, from: Data(parse.utf8)).candidates[0].amount == 3.5)
        let row = try JSONValue(encoding: StatementCommitRow(date: "2026-01-02", amount: 3.5, type: "outgoing", category: "Other", description: nil))
        #expect(row.object?.keys.contains("description") == true)
        let done = try JSONDecoder().decode(StatementCommitResponse.self, from: Data(#"{"committed":2,"skippedDuplicates":1}"#.utf8))
        #expect(done.committed == 2)
    }
}
