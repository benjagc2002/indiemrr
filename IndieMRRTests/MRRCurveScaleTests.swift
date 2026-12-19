import XCTest

final class MRRCurveScaleTests: XCTestCase {
    func testDomainPadsMinAndMax() {
        let s = MRRCurveScale(values: [100, 200], goal: nil)
        XCTAssertEqual(s.lower, 100 - 100 * MRRCurveScale.paddingFraction, accuracy: 0.0001)
        XCTAssertEqual(s.upper, 200 + 100 * MRRCurveScale.paddingFraction, accuracy: 0.0001)
        XCTAssertGreaterThan(s.fraction(100), 0)
        XCTAssertLessThan(s.fraction(200), 1)
    }

    func testGoalAboveSeriesIsInsideDomain() {
        let s = MRRCurveScale(values: [100, 200], goal: 500)
        XCTAssertGreaterThan(s.upper, 500)
        XCTAssertLessThan(s.fraction(500), 1)
        XCTAssertGreaterThan(s.fraction(500), s.fraction(200))
    }

    func testGoalBelowSeriesIsInsideDomain() {
        let s = MRRCurveScale(values: [300, 400], goal: 50)
        XCTAssertLessThan(s.lower, 50)
        XCTAssertGreaterThan(s.fraction(50), 0)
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
        XCTAssertLessThan(s.lower, 10)
        let e = MRRCurveScale(values: [], goal: nil)
        XCTAssertEqual(e.fraction(5), 0.5, accuracy: 1.0) // does not crash, stays in 0...1
        XCTAssertTrue((0...1).contains(e.fraction(5)))
    }

    func testFractionClamps() {
        let s = MRRCurveScale(values: [100, 200], goal: nil)
        XCTAssertEqual(s.fraction(-1000), 0)
        XCTAssertEqual(s.fraction(1000), 1)
    }
}
