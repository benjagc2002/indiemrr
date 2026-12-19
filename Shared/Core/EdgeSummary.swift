import Foundation

/// Pure view-model behind the edge shape: what to show and what VoiceOver says, derived from a snapshot.
struct EdgeSummary: Equatable, Sendable {
    enum Phase: Equatable, Sendable {
        /// No RevenueCat key yet.
        case notConnected
        /// Connected, but fewer than two history points: no curve to draw.
        case buildingHistory
        case ready
    }

    let phase: Phase
    let valueText: String
    /// "▲ 12%" / "▼ 3%"; nil when RevenueCat gave no 30-day delta.
    let deltaText: String?
    let deltaIsUp: Bool
    let goalPercent: Int
    let goalText: String
    let values: [Double]
    let goal: Double
    let symbol: String
    let activeSubs: String
    let trials: String
    let revenue28d: String
    /// True when the last refresh failed; turns the collapsed hint red.
    let needsAttention: Bool

    init(snapshot: WidgetSnapshot, errorMessage: String? = nil) {
        let symbol = snapshot.currencySymbol
        let finite = snapshot.sparklineValues.filter(\.isFinite)
        if !snapshot.isConfigured {
            phase = .notConnected
        } else if finite.count < 2 {
            phase = .buildingHistory
        } else {
            phase = .ready
        }
        self.symbol = symbol
        valueText = CurrencyFormatter.formatWholeCurrency(snapshot.totalMRR, symbol: symbol)
        deltaText = snapshot.delta30dPercent.map(CurrencyFormatter.formatDeltaPercent)
        deltaIsUp = (snapshot.delta30dPercent ?? 0) >= 0
        goal = snapshot.effectiveGoal
        goalPercent = GoalProgress.percent(value: snapshot.totalMRR, goal: goal)
        goalText = CurrencyFormatter.formatWholeCurrency(goal, symbol: symbol)
        values = finite
        activeSubs = CurrencyFormatter.formatCount(snapshot.activeSubscriptions)
        trials = CurrencyFormatter.formatCount(snapshot.activeTrials)
        revenue28d = CurrencyFormatter.formatCompactCurrency(snapshot.totalRevenue28d, symbol: symbol)
        needsAttention = snapshot.isConfigured && (snapshot.lastError != nil || errorMessage != nil)
    }

    /// "12%" from "▲ 12%" (the arrow carries no meaning for VoiceOver).
    var deltaMagnitude: String? {
        guard let deltaText else { return nil }
        return deltaText.drop { $0 == "▲" || $0 == "▼" || $0 == " " }.description
    }

    /// e.g. "MRR $1,284, up 12%". `localize` maps a key to its string (the app passes the bundle lookup).
    func voiceOverValue(localize: (String) -> String) -> String {
        switch phase {
        case .notConnected:
            return localize("indiemrr.edge.a11y.notConnected")
        case .buildingHistory, .ready:
            if needsAttention {
                return String(format: localize("indiemrr.edge.a11y.valueFailed"), valueText)
            }
            if let magnitude = deltaMagnitude, magnitude != "0%" {
                let word = localize(deltaIsUp ? "indiemrr.edge.a11y.up" : "indiemrr.edge.a11y.down")
                return String(format: localize("indiemrr.edge.a11y.valueDelta"), valueText, word, magnitude)
            }
            return String(format: localize("indiemrr.edge.a11y.value"), valueText)
        }
    }
}
