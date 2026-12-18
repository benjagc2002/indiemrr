import Foundation
import XCTest

final class MetricsAggregatorTests: XCTestCase {
    func testMultiProjectAggregationAndTopThreeSorting() {
        let now = Date(timeIntervalSince1970: 1_760_000_000)
        let projects: [ProjectMetrics] = [
            ProjectMetrics(
                projectID: "proj_tallies",
                projectName: "Tallies",
                mrr: 188,
                revenue28d: 216,
                activeSubscriptions: 41,
                activeTrials: 8,
                newCustomers: 7,
                activeUsers: 310,
                currencyCode: "USD",
                currencySymbol: "$",
                lastUpdatedAt: now
            ),
            ProjectMetrics(
                projectID: "proj_lumen",
                projectName: "Lumen",
                mrr: 684,
                revenue28d: 742,
                activeSubscriptions: 118,
                activeTrials: 24,
                newCustomers: 19,
                activeUsers: 980,
                currencyCode: "USD",
                currencySymbol: "$",
                lastUpdatedAt: now
            ),
            ProjectMetrics(
                projectID: "proj_tiny",
                projectName: "Beacon",
                mrr: 42,
                revenue28d: 50,
                activeSubscriptions: 9,
                activeTrials: 2,
                newCustomers: 1,
                activeUsers: 60,
                currencyCode: "USD",
                currencySymbol: "$",
                lastUpdatedAt: now
            ),
            ProjectMetrics(
                projectID: "proj_fjord",
                projectName: "Fjord",
                mrr: 412,
                revenue28d: 448,
                activeSubscriptions: 74,
                activeTrials: 14,
                newCustomers: 11,
                activeUsers: 552,
                currencyCode: "USD",
                currencySymbol: "$",
                lastUpdatedAt: now
            )
        ]

        let snapshot = MetricsAggregator.aggregate(
            projects: projects,
            history: MRRHistoryData(),
            appearanceMode: .glass,
            asOf: now
        )

        XCTAssertTrue(snapshot.isConfigured)
        XCTAssertFalse(snapshot.isDemoMode)
        XCTAssertEqual(snapshot.appearanceMode, .glass)
        XCTAssertEqual(snapshot.totalMRR, 1326, accuracy: 0.001)
        XCTAssertEqual(snapshot.totalRevenue28d, 1456, accuracy: 0.001)
        XCTAssertEqual(snapshot.activeSubscriptions, 242)
        XCTAssertEqual(snapshot.activeTrials, 48)
        XCTAssertEqual(snapshot.newCustomers, 38)
        XCTAssertEqual(snapshot.activeUsers, 1902)
        XCTAssertEqual(snapshot.projects.map(\.name), ["Lumen", "Fjord", "Tallies", "Beacon"])
        XCTAssertEqual(snapshot.topProjects.map(\.name), ["Lumen", "Fjord", "Tallies"])
    }

    func testDeduplicatesDuplicateProjectIDsPreferringLatestTimestamp() {
        let older = Date(timeIntervalSince1970: 1_760_000_000)
        let newer = older.addingTimeInterval(600)

        let first = ProjectMetrics(
            projectID: "proj_shared",
            projectName: "Lumen",
            mrr: 500,
            revenue28d: 520,
            activeSubscriptions: 80,
            activeTrials: 10,
            newCustomers: 5,
            activeUsers: 300,
            currencyCode: "USD",
            currencySymbol: "$",
            lastUpdatedAt: older
        )
        let second = ProjectMetrics(
            projectID: "proj_shared",
            projectName: "Lumen",
            mrr: 650,
            revenue28d: 700,
            activeSubscriptions: 95,
            activeTrials: 12,
            newCustomers: 8,
            activeUsers: 340,
            currencyCode: "USD",
            currencySymbol: "$",
            lastUpdatedAt: newer
        )

        let snapshot = MetricsAggregator.aggregate(
            projects: [first, second],
            history: MRRHistoryData(),
            appearanceMode: .dark,
            asOf: newer
        )

        XCTAssertEqual(snapshot.projects.count, 1)
        XCTAssertEqual(snapshot.totalMRR, 650, accuracy: 0.001)
        XCTAssertEqual(snapshot.activeSubscriptions, 95)
    }

    func testEmptyProjectsListAggregatesCleanly() {
        let now = Date(timeIntervalSince1970: 1_760_000_000)
        let snapshot = MetricsAggregator.aggregate(
            projects: [],
            history: MRRHistoryData(),
            appearanceMode: .light,
            asOf: now
        )

        XCTAssertTrue(snapshot.isConfigured)
        XCTAssertEqual(snapshot.totalMRR, 0)
        XCTAssertEqual(snapshot.currencyCode, "USD")
        XCTAssertTrue(snapshot.projects.isEmpty)
        XCTAssertTrue(snapshot.topProjects.isEmpty)
    }
}
