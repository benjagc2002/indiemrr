import Foundation
import XCTest

final class SparklineNormalizerTests: XCTestCase {
    func testEmptySeriesReturnsEmpty() {
        XCTAssertEqual(SparklineNormalizer.normalize([]), [])
    }

    func testSinglePointNormalizesToMidpoint() {
        XCTAssertEqual(SparklineNormalizer.normalize([1284]), [0.5])
    }

    func testFlatSeriesNormalizesToMidpoint() {
        XCTAssertEqual(SparklineNormalizer.normalize([500, 500, 500, 500]), [0.5, 0.5, 0.5, 0.5])
    }

    func testVaryingSeriesNormalizesToUnitRange() {
        let normalized = SparklineNormalizer.normalize([100, 150, 200, 300])
        XCTAssertEqual(normalized.count, 4)
        XCTAssertEqual(normalized[0], 0.0, accuracy: 0.0001)
        XCTAssertEqual(normalized[1], 0.25, accuracy: 0.0001)
        XCTAssertEqual(normalized[2], 0.5, accuracy: 0.0001)
        XCTAssertEqual(normalized[3], 1.0, accuracy: 0.0001)
    }

    func testNonFiniteValuesAreSanitizedSafely() {
        let normalized = SparklineNormalizer.normalize([.nan, 50, 100])
        XCTAssertEqual(normalized.count, 3)
        XCTAssertTrue(normalized.allSatisfy { $0.isFinite && $0 >= 0 && $0 <= 1 })
        XCTAssertEqual(normalized[0], 0.0, accuracy: 0.0001)
        XCTAssertEqual(normalized[1], 0.5, accuracy: 0.0001)
        XCTAssertEqual(normalized[2], 1.0, accuracy: 0.0001)
    }
}
