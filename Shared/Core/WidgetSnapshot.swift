import Foundation

struct ProjectSnapshot: Codable, Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let mrr: Double
    let revenue28d: Double
    let activeTrials: Int
    let activeSubscriptions: Int
}

enum StalenessEvaluator {
    static let defaultThreshold: TimeInterval = 2 * 60 * 60 // 2 hours

    static func isStale(
        lastUpdated: Date?,
        now: Date = Date(),
        threshold: TimeInterval = defaultThreshold
    ) -> Bool {
        guard let lastUpdated else { return false }
        return now.timeIntervalSince(lastUpdated) > threshold
    }
}

/// Non-secret snapshot shared between the host app and WidgetKit extension via the App Group container.
struct WidgetSnapshot: Codable, Equatable, Sendable {
    static let currentSchemaVersion = 1

    let schemaVersion: Int
    let isConfigured: Bool
    let isDemoMode: Bool
    var appearanceMode: AppearanceMode
    let currencyCode: String
    let currencySymbol: String
    let totalMRR: Double
    let totalRevenue28d: Double
    let newCustomers: Int
    let activeTrials: Int
    let activeSubscriptions: Int
    let activeUsers: Int
    let delta30dPercent: Double?
    let delta30dAmount: Double?
    let sparklineValues: [Double]
    let projects: [ProjectSnapshot]
    let lastUpdated: Date?
    let lastError: String?
    /// Monthly MRR goal driving the MRR ring. Optional so snapshots written by older builds still decode.
    var goalAmount: Double?

    /// MRR goal in effect (falls back to the default when none was stored).
    var effectiveGoal: Double {
        goalAmount.map(GoalProgress.sanitizedGoal) ?? GoalProgress.defaultGoal
    }

    var goalFraction: Double {
        GoalProgress.fraction(value: totalMRR, goal: effectiveGoal)
    }

    /// 28-day revenue averaged per day — the closest "today" figure RevenueCat's overview exposes.
    var dailyRevenue: Double {
        GoalProgress.dailyRevenue(revenue28d: totalRevenue28d)
    }

    var dailyRevenueFraction: Double {
        GoalProgress.fraction(
            value: dailyRevenue,
            goal: GoalProgress.dailyGoal(monthlyGoal: effectiveGoal)
        )
    }

    var trialShareFraction: Double {
        GoalProgress.trialShare(trials: activeTrials, activeSubscriptions: activeSubscriptions)
    }

    var topProjects: [ProjectSnapshot] {
        Array(projects.prefix(3))
    }

    func isStale(at now: Date = Date(), threshold: TimeInterval = StalenessEvaluator.defaultThreshold) -> Bool {
        guard isConfigured, !isDemoMode else { return false }
        return StalenessEvaluator.isStale(lastUpdated: lastUpdated, now: now, threshold: threshold)
    }

    static func unconfigured(appearanceMode: AppearanceMode = .automatic) -> WidgetSnapshot {
        WidgetSnapshot(
            schemaVersion: currentSchemaVersion,
            isConfigured: false,
            isDemoMode: false,
            appearanceMode: appearanceMode,
            currencyCode: "USD",
            currencySymbol: "$",
            totalMRR: 0,
            totalRevenue28d: 0,
            newCustomers: 0,
            activeTrials: 0,
            activeSubscriptions: 0,
            activeUsers: 0,
            delta30dPercent: nil,
            delta30dAmount: nil,
            sparklineValues: [],
            projects: [],
            lastUpdated: nil,
            lastError: nil
        )
    }
}
