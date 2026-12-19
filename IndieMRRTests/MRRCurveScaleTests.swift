import XCTest

final class MRRCurveScaleTests: XCTestCase {
    func testDomainFollowsSeriesWithPadding() {
        let s = MRRCurveScale(values: [100, 200], goal: nil)
        XCTAssertEqual(s.lower, 100 - 100 * MRRCurveScale.paddingFraction, accuracy: 0.0001)
        XCTAssertEqual(s.upper, 200 + 100 * MRRCurveScale.paddingFraction, accuracy: 0.0001)
        XCTAssertFalse(s.showsGoalLine)
    }

    func testFarGoalIsIgnoredAndShowsPill() {
        let s = MRRCurveScale(values: [100, 200], goal: 2_500)
        XCTAssertFalse(s.showsGoalLine)
        XCTAssertEqual(s.upper, 200 + 100 * MRRCurveScale.paddingFraction, accuracy: 0.0001)
    }

    func testGoalInsideRangeDrawsLine() {
        let s = MRRCurveScale(values: [100, 200], goal: 150)
        XCTAssertTrue(s.showsGoalLine)
        XCTAssertTrue((0...1).contains(s.fraction(150)))
    }

    func testGoalWithin25PercentAboveMaxDrawsLineAndFitsDomain() {
        let s = MRRCurveScale(values: [100, 200], goal: 240)
        XCTAssertTrue(s.showsGoalLine)
        XCTAssertGreaterThan(s.upper, 240)
        XCTAssertLessThan(s.fraction(240), 1)
    }

    func testGoalJustBeyond25PercentIsHidden() {
        XCTAssertFalse(MRRCurveScale(values: [100, 200], goal: 251).showsGoalLine)
    }

    func testFlatSeriesGetsAWindow() {
        let s = MRRCurveScale(values: [500, 500, 500], goal: nil)
        XCTAssertLessThan(s.lower, 500)
        XCTAssertGreaterThan(s.upper, 500)
        XCTAssertEqual(s.fraction(500), 0.5, accuracy: 0.0001)
    }

    func testNonFiniteAndEmptyAreSafe() {
        let s = MRRCurveScale(values: [.nan, 10, .infinity, 20], goal: .nan)
        XCTAssertTrue(s.lower.isFinite && s.upper.isFinite)
        XCTAssertFalse(s.showsGoalLine)
        let e = MRRCurveScale(values: [], goal: 5)
        XCTAssertTrue((0...1).contains(e.fraction(5)))
    }

    func testFractionClamps() {
        let s = MRRCurveScale(values: [100, 200], goal: nil)
        XCTAssertEqual(s.fraction(-1000), 0)
        XCTAssertEqual(s.fraction(1000), 1)
    }
}
