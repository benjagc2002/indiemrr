import Foundation
import XCTest

final class MRRHistoryStoreTests: XCTestCase {
    private var tempDir: URL!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("indiemrr-history-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
    }

    func testRecordPersistsAndReloadsPerProjectDailyMRR() throws {
        let fileURL = tempDir.appendingPathComponent("history.json")
        let store = MRRHistoryStore(fileURL: fileURL)
        let day1 = makeUTCDate(year: 2026, month: 5, day: 1)
        let day2 = makeUTCDate(year: 2026, month: 5, day: 2)

        try store.record(projects: [
            makeProject(id: "p1", mrr: 600),
            makeProject(id: "p2", mrr: 400)
        ], on: day1)

        try store.record(projects: [
            makeProject(id: "p1", mrr: 650),
            makeProject(id: "p2", mrr: 420)
        ], on: day2)

        let reloaded = MRRHistoryStore(fileURL: fileURL).load()
        XCTAssertEqual(reloaded.dailyByDate["2026-05-01"], ["p1": 600, "p2": 400])
        XCTAssertEqual(reloaded.dailyByDate["2026-05-02"], ["p1": 650, "p2": 420])
    }

    func testThirtyDayDeltaPositiveAndExactMatch() throws {
        let baselineDate = makeUTCDate(year: 2026, month: 4, day: 1)
        let currentDate = makeUTCDate(year: 2026, month: 5, day: 1) // 30 days later

        let history = MRRHistoryData(dailyByDate: [
            MRRHistoryStore.dateKey(for: baselineDate): ["p1": 700, "p2": 300],
            MRRHistoryStore.dateKey(for: currentDate): ["p1": 820, "p2": 380]
        ])

        let delta = try XCTUnwrap(
            MRRHistoryStore.delta30Days(history: history, currentMRR: 1200, asOf: currentDate)
        )

        XCTAssertEqual(delta.baselineMRR, 1000, accuracy: 0.001)
        XCTAssertEqual(delta.amountChange, 200, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(delta.percentChange), 20.0, accuracy: 0.001)
        XCTAssertEqual(delta.baselineDateKey, "2026-04-01")
    }

    func testThirtyDayDeltaNegativeAndNearestWithinTolerance() throws {
        let nearDate = makeUTCDate(year: 2026, month: 3, day: 30) // 32 days before May 1
        let currentDate = makeUTCDate(year: 2026, month: 5, day: 1)

        let history = MRRHistoryData(dailyByDate: [
            MRRHistoryStore.dateKey(for: nearDate): ["p1": 1000]
        ])

        let delta = try XCTUnwrap(
            MRRHistoryStore.delta30Days(history: history, currentMRR: 900, asOf: currentDate)
        )

        XCTAssertEqual(delta.baselineDateKey, "2026-03-30")
        XCTAssertEqual(delta.amountChange, -100, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(delta.percentChange), -10.0, accuracy: 0.001)
    }

    func testThirtyDayDeltaNilWhenHistoryTooShort() {
        let fiveDaysAgo = makeUTCDate(year: 2026, month: 4, day: 26)
        let currentDate = makeUTCDate(year: 2026, month: 5, day: 1)

        let history = MRRHistoryData(dailyByDate: [
            MRRHistoryStore.dateKey(for: fiveDaysAgo): ["p1": 900]
        ])

        let delta = MRRHistoryStore.delta30Days(history: history, currentMRR: 1000, asOf: currentDate)
        XCTAssertNil(delta)
    }

    func testThirtyDayDeltaHandlesZeroBaselineWithoutNaN() throws {
        let baselineDate = makeUTCDate(year: 2026, month: 4, day: 1)
        let currentDate = makeUTCDate(year: 2026, month: 5, day: 1)

        let history = MRRHistoryData(dailyByDate: [
            MRRHistoryStore.dateKey(for: baselineDate): ["p1": 0]
        ])

        let delta = try XCTUnwrap(
            MRRHistoryStore.delta30Days(history: history, currentMRR: 250, asOf: currentDate)
        )
        XCTAssertEqual(delta.amountChange, 250, accuracy: 0.001)
        XCTAssertNil(delta.percentChange)
    }

    func testSparklineSeriesReturnsChronologicalDailyTotals() {
        let day1 = makeUTCDate(year: 2026, month: 4, day: 28)
        let day2 = makeUTCDate(year: 2026, month: 4, day: 29)
        let day3 = makeUTCDate(year: 2026, month: 4, day: 30)
        let today = makeUTCDate(year: 2026, month: 5, day: 1)

        let history = MRRHistoryData(dailyByDate: [
            MRRHistoryStore.dateKey(for: day3): ["p1": 300],
            MRRHistoryStore.dateKey(for: day1): ["p1": 100, "p2": 50],
            MRRHistoryStore.dateKey(for: day2): ["p1": 200]
        ])

        let series = MRRHistoryStore.sparklineSeries(
            history: history,
            days: 30,
            asOf: today,
            currentMRR: 350
        )

        XCTAssertEqual(series, [150, 200, 300, 350])
    }

    private func makeProject(id: String, mrr: Double) -> ProjectMetrics {
        ProjectMetrics(
            projectID: id,
            projectName: id,
            mrr: mrr,
            revenue28d: mrr,
            activeSubscriptions: 10,
            activeTrials: 2,
            newCustomers: 1,
            activeUsers: 50,
            currencyCode: "USD",
            currencySymbol: "$",
            lastUpdatedAt: nil
        )
    }

    private func makeUTCDate(year: Int, month: Int, day: Int) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }
}
