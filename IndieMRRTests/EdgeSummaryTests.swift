import XCTest

final class EdgeSummaryTests: XCTestCase {
    private let english: [String: String] = [
        "indiemrr.edge.a11y.value": "MRR %@",
        "indiemrr.edge.a11y.valueDelta": "MRR %@, %@ %@",
        "indiemrr.edge.a11y.valueFailed": "MRR %@, last refresh failed",
        "indiemrr.edge.a11y.notConnected": "Not connected",
        "indiemrr.edge.a11y.up": "up",
        "indiemrr.edge.a11y.down": "down",
    ]

    private func say(_ s: EdgeSummary) -> String { s.voiceOverValue { english[$0] ?? $0 } }

    private func snapshot(mrr: Double = 1284, delta: Double? = 12.04, values: [Double] = [1146, 1200, 1284],
                          error: String? = nil, configured: Bool = true) -> WidgetSnapshot {
        WidgetSnapshot(
            schemaVersion: WidgetSnapshot.currentSchemaVersion, isConfigured: configured, isDemoMode: false,
            appearanceMode: .dark, currencyCode: "USD", currencySymbol: "$", totalMRR: mrr,
            totalRevenue28d: 1406, newCustomers: 3, activeTrials: 46, activeSubscriptions: 233, activeUsers: 10,
            delta30dPercent: delta, delta30dAmount: nil, sparklineValues: values, projects: [],
            lastUpdated: nil, lastError: error, goalAmount: 2500)
    }

    func testValueFormattingMatchesThePopover() {
        let s = EdgeSummary(snapshot: snapshot())
        XCTAssertEqual(s.valueText, "$1,284")
        XCTAssertEqual(s.deltaText, "▲ 12%")
        XCTAssertEqual(s.goalPercent, 51)
        XCTAssertEqual(s.activeSubs, "233")
        XCTAssertEqual(s.trials, "46")
        XCTAssertEqual(s.revenue28d, "$1,406")
        XCTAssertEqual(s.phase, .ready)
        XCTAssertFalse(s.needsAttention)
    }

    func testVoiceOverValueSaysDirectionAndMagnitude() {
        XCTAssertEqual(say(EdgeSummary(snapshot: snapshot())), "MRR $1,284, up 12%")
        XCTAssertEqual(say(EdgeSummary(snapshot: snapshot(mrr: 912, delta: -8.4))), "MRR $912, down 8%")
        XCTAssertEqual(say(EdgeSummary(snapshot: snapshot(delta: nil))), "MRR $1,284")
        XCTAssertEqual(say(EdgeSummary(snapshot: snapshot(delta: 0.01))), "MRR $1,284")
    }

    func testFailedRefreshTurnsAttentionOnAndSaysSo() {
        let fromSnapshot = EdgeSummary(snapshot: snapshot(error: "HTTP 500"))
        XCTAssertTrue(fromSnapshot.needsAttention)
        XCTAssertEqual(say(fromSnapshot), "MRR $1,284, last refresh failed")
        let fromStore = EdgeSummary(snapshot: snapshot(), errorMessage: "offline")
        XCTAssertTrue(fromStore.needsAttention)
    }

    func testNoKeyIsNotAnAlertAndHasItsOwnPlaceholder() {
        let s = EdgeSummary(snapshot: .unconfigured(appearanceMode: .dark), errorMessage: "ignored")
        XCTAssertEqual(s.phase, .notConnected)
        XCTAssertFalse(s.needsAttention)
        XCTAssertEqual(say(s), "Not connected")
    }

    func testShortHistoryIsBuildingNotAChart() {
        XCTAssertEqual(EdgeSummary(snapshot: snapshot(values: [96])).phase, .buildingHistory)
        XCTAssertEqual(EdgeSummary(snapshot: snapshot(values: [])).phase, .buildingHistory)
        XCTAssertEqual(EdgeSummary(snapshot: snapshot(values: [1, .nan, 3])).values, [1, 3])
    }
}
