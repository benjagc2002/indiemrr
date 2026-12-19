import Foundation

/// Pure y-scaling behind the popover's MRR curve.
/// The domain follows the series (plus padding). The goal only joins it when it is close enough
/// to read as a line: inside the padded series range, or at most 25% above the series max.
/// A far goal is not drawn; the UI shows a pill instead.
struct MRRCurveScale: Equatable, Sendable {
    let lower: Double
    let upper: Double
    /// True when the dashed goal line belongs on the chart.
    let showsGoalLine: Bool

    static let paddingFraction = 0.15
    static let goalReach = 1.25

    init(values: [Double], goal: Double?, padding: Double = MRRCurveScale.paddingFraction) {
        let finite = values.filter(\.isFinite)
        guard let lo = finite.min(), let hi = finite.max() else {
            lower = 0
            upper = 1
            showsGoalLine = false
            return
        }
        let span = hi - lo
        let pad = span > 0 ? span * max(padding, 0) : max(abs(hi) * 0.05, 1)
        var low = lo - pad
        var high = hi + pad

        var show = false
        if let goal, goal.isFinite, goal > 0, goal >= low, goal <= max(hi * Self.goalReach, high) {
            show = true
            if goal > high { high = goal + pad }
            low = min(low, goal - pad)
        }
        lower = low
        upper = high
        showsGoalLine = show
    }

    /// 0 at the bottom of the plot, 1 at the top. Clamped to `0...1`.
    func fraction(_ value: Double) -> Double {
        guard value.isFinite, upper > lower else { return 0.5 }
        return min(max((value - lower) / (upper - lower), 0), 1)
    }
}
