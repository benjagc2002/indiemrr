import Foundation

/// Pure y-scaling behind the popover's MRR curve.
/// The domain always contains every finite value and, when set, the goal, plus a little padding.
struct MRRCurveScale: Equatable, Sendable {
    let lower: Double
    let upper: Double

    static let paddingFraction = 0.12

    init(values: [Double], goal: Double?, padding: Double = MRRCurveScale.paddingFraction) {
        var items = values.filter(\.isFinite)
        if let goal, goal.isFinite, goal > 0 { items.append(goal) }
        guard let lo = items.min(), let hi = items.max() else {
            lower = 0
            upper = 1
            return
        }
        let span = hi - lo
        // A flat series still gets a visible window around it.
        let pad = span > 0 ? span * max(padding, 0) : max(abs(hi) * 0.05, 1)
        lower = lo - pad
        upper = hi + pad
    }

    /// 0 at the bottom of the plot, 1 at the top. Clamped to `0...1`.
    func fraction(_ value: Double) -> Double {
        guard value.isFinite, upper > lower else { return 0.5 }
        return min(max((value - lower) / (upper - lower), 0), 1)
    }
}
