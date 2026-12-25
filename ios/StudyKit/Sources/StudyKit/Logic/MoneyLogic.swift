import Foundation

/// /api/starling/balance: one Space inside an account.
public struct StarlingSpaceBalance: Codable, Sendable, Hashable, Identifiable {
    public var externalId, name: String
    public var minorUnits: Int
    public var currency: String
    /// "savings_goal" or "spending_space".
    public var spaceType: String
    public var id: String { externalId }
    public init(externalId: String, name: String, minorUnits: Int, currency: String = "GBP", spaceType: String = "savings_goal") {
        self.externalId = externalId; self.name = name; self.minorUnits = minorUnits
        self.currency = currency; self.spaceType = spaceType
    }
}

/// /api/starling/balance: `minorUnits` already includes the Spaces.
public struct StarlingAccountBalance: Codable, Sendable, Hashable, Identifiable {
    public var externalId, name: String
    public var minorUnits: Int
    public var currency: String
    public var spaces: [StarlingSpaceBalance]
    public var id: String { externalId }
    public init(externalId: String, name: String, minorUnits: Int, currency: String = "GBP", spaces: [StarlingSpaceBalance] = []) {
        self.externalId = externalId; self.name = name; self.minorUnits = minorUnits
        self.currency = currency; self.spaces = spaces
    }
}

public struct StarlingBalanceResponse: Codable, Sendable, Hashable {
    public var accounts: [StarlingAccountBalance]
    public init(accounts: [StarlingAccountBalance]) { self.accounts = accounts }
}

/// /api/money/statement-import/parse: one row read off a PDF.
public struct StatementLineCandidate: Codable, Sendable, Hashable {
    public var raw, date: String
    /// Pounds.
    public var amount: Double
    /// "income" or "outgoing".
    public var type: String
    public var category, description: String
    public init(raw: String, date: String, amount: Double, type: String, category: String, description: String) {
        self.raw = raw; self.date = date; self.amount = amount; self.type = type
        self.category = category; self.description = description
    }
}

public struct StatementParseResponse: Codable, Sendable, Hashable {
    public var candidates: [StatementLineCandidate]
    public var originalFilename: String
    public init(candidates: [StatementLineCandidate], originalFilename: String) {
        self.candidates = candidates; self.originalFilename = originalFilename
    }
}

public struct StatementCommitRow: Codable, Sendable, Hashable {
    public var date: String
    public var amount: Double
    public var type, category: String
    public var description: String?
    public init(date: String, amount: Double, type: String, category: String, description: String?) {
        self.date = date; self.amount = amount; self.type = type; self.category = category; self.description = description
    }
    /// `description` is always sent: the bulk insert rejects rows whose keys differ.
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(date, forKey: .date)
        try c.encode(amount, forKey: .amount)
        try c.encode(type, forKey: .type)
        try c.encode(category, forKey: .category)
        try c.encode(description, forKey: .description)
    }
}

public struct StatementCommitRequest: Codable, Sendable, Hashable {
    public var accountId: String
    public var originalFilename: String?
    public var rows: [StatementCommitRow]
    public init(accountId: String, originalFilename: String?, rows: [StatementCommitRow]) {
        self.accountId = accountId; self.originalFilename = originalFilename; self.rows = rows
    }
}

public struct StatementCommitResponse: Codable, Sendable, Hashable {
    public var committed, skippedDuplicates: Int
    public init(committed: Int, skippedDuplicates: Int) { self.committed = committed; self.skippedDuplicates = skippedDuplicates }
}

/// Balances, net change and spending (lib/money.ts, lib/money/accounts.ts, the Money widgets).
public enum MoneyLogic {
    // MARK: Which rows moved money

    private static let failedOrZero: Set<String> = ["DECLINED", "REVERSED", "RETRACTED", "ACCOUNT_CHECK"]
    private static let pending: Set<String> = ["UPCOMING"]

    public static func isSuccessfulStarlingStatus(_ status: String?) -> Bool {
        status.map { !failedOrZero.contains($0) && !pending.contains($0) } ?? true
    }
    public static func isPendingStarlingStatus(_ status: String?) -> Bool { status.map(pending.contains) ?? false }

    public static func isSuccessful(_ t: MoneyTransaction) -> Bool {
        t.source != "starling" || isSuccessfulStarlingStatus(t.starlingStatus)
    }
    /// Declined, reversed or £0 bank rows: listed (flagged) but never counted.
    public static func isFailedOrZero(_ t: MoneyTransaction) -> Bool {
        t.source == "starling" && (t.starlingStatus.map(failedOrZero.contains) ?? false)
    }
    /// What balance and spending maths must use.
    public static func successful(_ ts: [MoneyTransaction]) -> [MoneyTransaction] { ts.filter(isSuccessful) }
    /// What the transactions list shows.
    public static func forDisplay(_ ts: [MoneyTransaction]) -> [MoneyTransaction] {
        ts.filter { isSuccessful($0) || isFailedOrZero($0) }
    }

    // MARK: Amounts

    public enum ChangePeriod: String, Sendable, Hashable, CaseIterable {
        case day, week, month, threeMonth = "3month"
        public var days: Int {
            switch self { case .day: 1; case .week: 7; case .month: 30; case .threeMonth: 90 }
        }
        public var label: String {
            switch self { case .day: "Day"; case .week: "Week"; case .month: "Month"; case .threeMonth: "3M" }
        }
    }

    /// Pence. Bank rows carry them; manual rows only have pounds.
    public static func minorUnits(_ t: MoneyTransaction) -> Int {
        t.amountMinorUnits ?? t.amount.map { jsRound($0 * 100) } ?? 0
    }
    private static func signed(_ t: MoneyTransaction) -> Int { t.type == "income" ? minorUnits(t) : -minorUnits(t) }

    public static func formatPounds(_ minorUnits: Int) -> String {
        let a = abs(minorUnits)
        return "\(minorUnits < 0 ? "-" : "")£\(a / 100).\(String(format: "%02d", a % 100))"
    }

    public static func formatRelativeTime(_ iso: String?, now: Date) -> String {
        guard let date = Instant.parse(iso) else { return "never" }
        let minutes = jsRound(now.timeIntervalSince(date) / 60)
        if minutes < 1 { return "just now" }
        if minutes < 60 { return "\(minutes)m ago" }
        let hours = jsRound(Double(minutes) / 60)
        if hours < 24 { return "\(hours)h ago" }
        return "\(jsRound(Double(hours) / 24))d ago"
    }

    /// Rolling (not calendar) net change.
    public static func netChange(_ ts: [MoneyTransaction], period: ChangePeriod, source: String? = nil, now: Date) -> Int {
        let cutoff = LondonDay.shift(LondonDay.key(now), -period.days)
        return ts.filter { $0.date >= cutoff && (source == nil || $0.source == source) }.reduce(0) { $0 + signed($1) }
    }

    // MARK: Accounts

    public struct Balance: Sendable, Hashable {
        public let minorUnits: Int
        public let currency: String
        public init(minorUnits: Int, currency: String = "GBP") { self.minorUnits = minorUnits; self.currency = currency }
    }

    /// The live Starling call: in flight, failed or not connected, or done.
    public enum Live: Sendable, Hashable {
        case loading, unavailable, ready([StarlingAccountBalance])
    }
    public enum BalanceState: Sendable, Hashable {
        case loading, unavailable, amount(Balance)
    }
    public enum SpacesState: Sendable, Hashable {
        case loading, unavailable, spaces([StarlingSpaceBalance])
    }

    /// Manual accounts only: opening balance plus their own transactions.
    public static func computeAccountBalance(_ account: Account, _ ts: [MoneyTransaction]) -> Balance {
        let net = ts.filter { $0.accountId == account.id }.reduce(0) { $0 + signed($1) }
        return Balance(minorUnits: account.openingBalanceMinorUnits + net, currency: account.currency)
    }

    public static func resolveAccountBalance(_ account: Account, _ ts: [MoneyTransaction], live: Live) -> BalanceState {
        if account.source == "manual" { return .amount(computeAccountBalance(account, ts)) }
        switch live {
        case .loading: return .loading
        case .unavailable: return .unavailable
        case .ready(let all):
            guard let m = all.first(where: { $0.externalId == account.externalId }) else { return .unavailable }
            return .amount(Balance(minorUnits: m.minorUnits, currency: m.currency))
        }
    }

    /// A breakdown of the balance, never added to it.
    public static func resolveAccountSpaces(_ account: Account, live: Live) -> SpacesState {
        if account.source == "manual" { return .spaces([]) }
        switch live {
        case .loading: return .loading
        case .unavailable: return .unavailable
        case .ready(let all):
            return all.first { $0.externalId == account.externalId }.map { .spaces($0.spaces) } ?? .unavailable
        }
    }

    public static func accountNetChange(_ account: Account, _ ts: [MoneyTransaction], period: ChangePeriod, now: Date) -> Int {
        netChange(ts.filter { $0.accountId == account.id }, period: period, now: now)
    }

    /// Pinned first, then oldest first.
    public static func sortAccounts(_ accounts: [Account]) -> [Account] {
        accounts.stableSorted {
            $0.isPinned != $1.isPinned ? ($0.isPinned ? -1 : 1) : compare($0.createdAt, $1.createdAt)
        }
    }

    public static func computeOverallBalance(_ balances: [Balance]) -> Balance {
        Balance(minorUnits: balances.reduce(0) { $0 + $1.minorUnits }, currency: balances.first?.currency ?? "GBP")
    }
    public static func hasMixedCurrencies(_ balances: [Balance]) -> Bool { Set(balances.map(\.currency)).count > 1 }

    public static func overallNetChange(_ accounts: [Account], _ ts: [MoneyTransaction], period: ChangePeriod, now: Date) -> Int {
        let ids = Set(accounts.map(\.id))
        return netChange(ts.filter { $0.accountId.map(ids.contains) ?? false }, period: period, now: now)
    }

    public struct Headline: Sendable, Hashable {
        public let total: Balance
        public let accountCount: Int
        public let anyLoading, anyUnavailable, mixedCurrencies: Bool
        public let changeMinorUnits: Int
        public init(total: Balance, accountCount: Int, anyLoading: Bool, anyUnavailable: Bool, mixedCurrencies: Bool,
                    changeMinorUnits: Int) {
            self.total = total; self.accountCount = accountCount; self.anyLoading = anyLoading
            self.anyUnavailable = anyUnavailable; self.mixedCurrencies = mixedCurrencies; self.changeMinorUnits = changeMinorUnits
        }
    }

    /// The overall balance card. Hidden accounts are left out of every figure.
    public static func headline(_ accounts: [Account], _ ts: [MoneyTransaction], live: Live, period: ChangePeriod,
                                now: Date) -> Headline {
        let shown = accounts.filter { !$0.isHidden }, moved = successful(ts)
        var balances: [Balance] = [], loading = false, unavailable = false
        for account in sortAccounts(shown) {
            switch resolveAccountBalance(account, moved, live: live) {
            case .loading: loading = true
            case .unavailable: unavailable = true
            case .amount(let b): balances.append(b)
            }
        }
        return Headline(total: computeOverallBalance(balances), accountCount: shown.count, anyLoading: loading,
                        anyUnavailable: unavailable, mixedCurrencies: hasMixedCurrencies(balances),
                        changeMinorUnits: overallNetChange(shown, moved, period: period, now: now))
    }

    // MARK: Spending breakdown

    public struct Slice: Sendable, Hashable, Identifiable {
        public let label: String
        public let minorUnits: Int
        public let percent: Int
        /// The catch-all for everything past the top three.
        public let isOther: Bool
        public var id: String { isOther ? "other:\(label)" : label }
        public init(label: String, minorUnits: Int, percent: Int, isOther: Bool) {
            self.label = label; self.minorUnits = minorUnits; self.percent = percent; self.isOther = isOther
        }
    }

    /// This month's spending: the three biggest categories, then "Other". Empty when nothing was spent.
    public static func spendingBreakdown(_ ts: [MoneyTransaction], now: Date) -> [Slice] {
        let month = String(LondonDay.key(now).prefix(7))
        var order: [String] = [], totals: [String: Int] = [:]
        for t in successful(ts) where t.type == "outgoing" && t.date.hasPrefix(month) {
            if totals[t.category] == nil { order.append(t.category) }
            totals[t.category, default: 0] += minorUnits(t)
        }
        let sorted = order.map { ($0, totals[$0]!) }.stableSorted { compare($1.1, $0.1) }
        var parts = sorted.prefix(3).map { (label: $0.0, value: $0.1, other: false) }
        let other = sorted.dropFirst(3).reduce(0) { $0 + $1.1 }
        if other > 0 { parts.append(("Other", other, true)) }
        let total = parts.reduce(0) { $0 + $1.value }
        if total == 0 { return [] }
        return parts.map {
            Slice(label: $0.label, minorUnits: $0.value, percent: jsRound(Double($0.value) / Double(total) * 100),
                  isOther: $0.other)
        }
    }
}
