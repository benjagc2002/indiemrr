import Foundation

/// Pure progress math behind the neon rings (MRR goal, daily revenue, trial share).
enum GoalProgress {
    /// Monthly MRR goal used until the user picks their own.
    static let defaultGoal: Double = 1_000
    /// Days used to turn a monthly goal / 28-day revenue into a per-day figure.
    static let daysPerMonth: Double = 30
    static let revenueWindowDays: Double = 28

    /// `value / goal` clamped to `0...1`. Non-finite values and goals `<= 0` yield `0`.
    static func fraction(value: Double, goal: Double) -> Double {
        guard value.isFinite, goal.isFinite, goal > 0, value > 0 else { return 0 }
        return min(value / goal, 1)
    }

    /// Whole-number percentage of the goal. Can exceed 100 (a beaten goal reads "130%").
    static func percent(value: Double, goal: Double) -> Int {
        guard value.isFinite, goal.isFinite, goal > 0, value > 0 else { return 0 }
        return Int((value / goal * 100).rounded())
    }

    /// RevenueCat's overview only exposes a 28-day revenue window, so "today" is its daily average.
    static func dailyRevenue(revenue28d: Double) -> Double {
        guard revenue28d.isFinite, revenue28d > 0 else { return 0 }
        return revenue28d / revenueWindowDays
    }

    /// The per-day slice of a monthly goal.
    static func dailyGoal(monthlyGoal: Double) -> Double {
        guard monthlyGoal.isFinite, monthlyGoal > 0 else { return 0 }
        return monthlyGoal / daysPerMonth
    }

    /// Share of the subscriber funnel that is still in a trial: `trials / (trials + active)`.
    static func trialShare(trials: Int, activeSubscriptions: Int) -> Double {
        let t = max(trials, 0)
        let total = t + max(activeSubscriptions, 0)
        guard total > 0 else { return 0 }
        return Double(t) / Double(total)
    }

    /// Sanitizes a user-entered goal: finite and at least 1, otherwise the default.
    static func sanitizedGoal(_ raw: Double) -> Double {
        guard raw.isFinite, raw >= 1 else { return defaultGoal }
        return raw
    }
}
