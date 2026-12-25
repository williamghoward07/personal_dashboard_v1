import Foundation

/// The daily AI budgets and the totals on the AI Usage page (lib/ai/constants.ts, app/ai-usage).
public enum AiUsageLogic {
    /// Everything except Blackboard processing.
    public static let dailyCallCap = 200
    /// Blackboard processing (`bb_` features) has its own budget.
    public static let bbDailyCallCap = 80
    public static let bbFeaturePrefix = "bb_"
    /// How many of the latest calls the page reads and totals.
    public static let rowLimit = 100

    public enum Scope: String, Sendable, Hashable { case bb, shared }
    public struct Budget: Sendable, Hashable {
        public let scope: Scope
        public let cap: Int
        public init(scope: Scope, cap: Int) { self.scope = scope; self.cap = cap }
    }

    public static func isBlackboardFeature(_ feature: String) -> Bool { feature.hasPrefix(bbFeaturePrefix) }
    public static func budget(for feature: String) -> Budget {
        isBlackboardFeature(feature) ? Budget(scope: .bb, cap: bbDailyCallCap) : Budget(scope: .shared, cap: dailyCallCap)
    }

    public static func featureLabel(_ feature: String) -> String {
        let labels = ["search": "Search", "search_answer": "Search answers", "search_act": "Search actions",
                      "people_quick_add": "People quick-add", "brain_dump": "Capture / brain dump"]
        return labels[feature] ?? feature
    }

    public struct FeatureTotal: Sendable, Hashable, Identifiable {
        public let feature: String
        public let count: Int
        public let costUsd: Double
        public var id: String { feature }
        public init(feature: String, count: Int, costUsd: Double) { self.feature = feature; self.count = count; self.costUsd = costUsd }
    }

    public struct Summary: Sendable, Hashable {
        /// Calls today against `dailyCallCap` (Blackboard not included).
        public let todayCount: Int
        public let ringPercent: Int
        public let totalCostUsd: Double
        /// Most-called first.
        public let byFeature: [FeatureTotal]
        public init(todayCount: Int, ringPercent: Int, totalCostUsd: Double, byFeature: [FeatureTotal]) {
            self.todayCount = todayCount; self.ringPercent = ringPercent
            self.totalCostUsd = totalCostUsd; self.byFeature = byFeature
        }
    }

    /// `rows` are the latest `rowLimit` calls, newest first.
    public static func summary(_ rows: [AiUsageRow], now: Date) -> Summary {
        let today = LondonDay.key(now)
        let count = rows.count { $0.day == today && !isBlackboardFeature($0.feature) }
        var order: [String] = [], totals: [String: (count: Int, cost: Double)] = [:]
        for r in rows {
            if totals[r.feature] == nil { order.append(r.feature) }
            totals[r.feature, default: (0, 0)].count += 1
            totals[r.feature, default: (0, 0)].cost += r.estCostUsd
        }
        return Summary(
            todayCount: count,
            ringPercent: min(100, jsRound(Double(count) / Double(dailyCallCap) * 100)),
            totalCostUsd: rows.reduce(0) { $0 + $1.estCostUsd },
            byFeature: order.map { FeatureTotal(feature: $0, count: totals[$0]!.count, costUsd: totals[$0]!.cost) }
                .stableSorted { compare($1.count, $0.count) })
    }
}
