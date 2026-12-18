import Foundation
import XCTest

final class StalenessTests: XCTestCase {
    func testFreshSnapshotIsNotStale() {
        let updated = Date(timeIntervalSince1970: 1_760_000_000)
        let oneHourLater = updated.addingTimeInterval(3600)
        XCTAssertFalse(StalenessEvaluator.isStale(lastUpdated: updated, now: oneHourLater))
    }

    func testExactTwoHourBoundaryIsNotStale() {
        let updated = Date(timeIntervalSince1970: 1_760_000_000)
        let twoHoursLater = updated.addingTimeInterval(2 * 60 * 60)
        XCTAssertFalse(StalenessEvaluator.isStale(lastUpdated: updated, now: twoHoursLater))
    }

    func testPastTwoHoursIsStale() {
        let updated = Date(timeIntervalSince1970: 1_760_000_000)
        let pastTwoHours = updated.addingTimeInterval(2 * 60 * 60 + 1)
        XCTAssertTrue(StalenessEvaluator.isStale(lastUpdated: updated, now: pastTwoHours))
    }

    func testNilLastUpdatedIsNotStale() {
        XCTAssertFalse(StalenessEvaluator.isStale(lastUpdated: nil, now: Date()))
    }

    func testWidgetSnapshotStalenessRespectsConfiguredAndDemoState() {
        let updated = Date(timeIntervalSince1970: 1_760_000_000)
        let threeHoursLater = updated.addingTimeInterval(3 * 60 * 60)

        let unconfigured = WidgetSnapshot.unconfigured()
        XCTAssertFalse(unconfigured.isStale(at: threeHoursLater))

        let demo = DemoData.snapshot(referenceDate: updated)
        XCTAssertFalse(demo.isStale(at: threeHoursLater))

        let live = MetricsAggregator.aggregate(
            projects: [],
            history: MRRHistoryData(),
            appearanceMode: .dark,
            asOf: updated
        )
        XCTAssertTrue(live.isStale(at: threeHoursLater))
        XCTAssertFalse(live.isStale(at: updated.addingTimeInterval(1800)))
    }

    func testSnapshotStoreRoundTripContainsNoSecretKeys() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("indiemrr-snapshot-tests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let fileURL = tempDir.appendingPathComponent("snapshot.json")
        let store = SnapshotStore(fileURL: fileURL)

        let fixedDate = Date(timeIntervalSince1970: 1_760_000_000)
        let snapshot = DemoData.snapshot(appearanceMode: .glass, referenceDate: fixedDate)
        try store.save(snapshot)

        let rawJSON = try String(contentsOf: fileURL, encoding: .utf8)
        XCTAssertFalse(rawJSON.contains("sk_"))
        XCTAssertFalse(rawJSON.contains("secretKey"))

        let reloaded = try XCTUnwrap(store.load())
        XCTAssertEqual(reloaded, snapshot)
    }
}
