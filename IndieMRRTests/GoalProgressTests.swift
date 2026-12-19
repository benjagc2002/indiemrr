import Foundation
import XCTest

final class GoalProgressTests: XCTestCase {
    func testFractionIsClampedToUnitRange() {
        XCTAssertEqual(GoalProgress.fraction(value: 480, goal: 1000), 0.48, accuracy: 1e-9)
        XCTAssertEqual(GoalProgress.fraction(value: 1000, goal: 1000), 1)
        XCTAssertEqual(GoalProgress.fraction(value: 4000, goal: 1000), 1)
        XCTAssertEqual(GoalProgress.fraction(value: -5, goal: 1000), 0)
        XCTAssertEqual(GoalProgress.fraction(value: 0, goal: 1000), 0)
    }

    func testFractionHandlesInvalidGoalAndValues() {
        XCTAssertEqual(GoalProgress.fraction(value: 100, goal: 0), 0)
        XCTAssertEqual(GoalProgress.fraction(value: 100, goal: -10), 0)
        XCTAssertEqual(GoalProgress.fraction(value: .nan, goal: 1000), 0)
        XCTAssertEqual(GoalProgress.fraction(value: 100, goal: .infinity), 0)
    }

    func testPercentCanExceedOneHundred() {
        XCTAssertEqual(GoalProgress.percent(value: 480, goal: 1000), 48)
        XCTAssertEqual(GoalProgress.percent(value: 1300, goal: 1000), 130)
        XCTAssertEqual(GoalProgress.percent(value: 1, goal: 0), 0)
    }

    func testDailyRevenueAndDailyGoal() {
        XCTAssertEqual(GoalProgress.dailyRevenue(revenue28d: 280), 10, accuracy: 1e-9)
        XCTAssertEqual(GoalProgress.dailyRevenue(revenue28d: -3), 0)
        XCTAssertEqual(GoalProgress.dailyGoal(monthlyGoal: 3000), 100, accuracy: 1e-9)
        XCTAssertEqual(GoalProgress.dailyGoal(monthlyGoal: 0), 0)
    }

    func testTrialShare() {
        XCTAssertEqual(GoalProgress.trialShare(trials: 10, activeSubscriptions: 30), 0.25, accuracy: 1e-9)
        XCTAssertEqual(GoalProgress.trialShare(trials: 0, activeSubscriptions: 0), 0)
        XCTAssertEqual(GoalProgress.trialShare(trials: 5, activeSubscriptions: 0), 1)
        XCTAssertEqual(GoalProgress.trialShare(trials: -4, activeSubscriptions: 4), 0)
    }

    func testSanitizedGoalFallsBackToDefault() {
        XCTAssertEqual(GoalProgress.sanitizedGoal(2500), 2500)
        XCTAssertEqual(GoalProgress.sanitizedGoal(0), GoalProgress.defaultGoal)
        XCTAssertEqual(GoalProgress.sanitizedGoal(.nan), GoalProgress.defaultGoal)
    }

    func testSnapshotGoalFractionsUseDemoData() {
        var snapshot = DemoData.snapshot()
        snapshot.goalAmount = 2_568 // exactly 2 × the demo MRR
        XCTAssertEqual(snapshot.goalFraction, 0.5, accuracy: 1e-9)
        snapshot.goalAmount = nil
        XCTAssertEqual(snapshot.effectiveGoal, GoalProgress.defaultGoal)
        XCTAssertEqual(snapshot.goalFraction, 1) // demo MRR exceeds the default goal
    }

    func testSnapshotDecodesWithoutGoalField() throws {
        let encoder = JSONEncoder()
        var snapshot = DemoData.snapshot()
        snapshot.goalAmount = 1234
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: encoder.encode(snapshot)) as? [String: Any])
        json.removeValue(forKey: "goalAmount")
        let legacy = try JSONSerialization.data(withJSONObject: json)
        let decoded = try JSONDecoder().decode(WidgetSnapshot.self, from: legacy)
        XCTAssertNil(decoded.goalAmount)
    }
}
