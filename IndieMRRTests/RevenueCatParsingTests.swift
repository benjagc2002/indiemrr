import Foundation
import XCTest

final class RevenueCatParsingTests: XCTestCase {
    func testParseOverviewWithAllKnownMetrics() throws {
        let json = """
        {
          "object": "overview_metrics",
          "metrics": [
            { "id": "mrr", "name": "MRR", "unit": "$", "period": "P0D", "value": 684.5, "last_updated_at": 1734500000000 },
            { "id": "revenue", "name": "Revenue", "unit": "$", "period": "P28D", "value": 742.25 },
            { "id": "active_subscriptions", "name": "Active Subscriptions", "unit": "#", "value": 118 },
            { "id": "active_trials", "name": "Active Trials", "unit": "#", "value": 24 },
            { "id": "new_customers", "name": "New Customers", "unit": "#", "value": 19 },
            { "id": "active_users", "name": "Active Users", "unit": "#", "value": 920 }
          ]
        }
        """

        let metrics = try RevenueCatParser.parseOverview(
            from: Data(json.utf8),
            projectID: "proj_synthetic_1",
            projectName: "Lumen"
        )

        XCTAssertEqual(metrics.projectID, "proj_synthetic_1")
        XCTAssertEqual(metrics.projectName, "Lumen")
        XCTAssertEqual(metrics.mrr, 684.5, accuracy: 0.001)
        XCTAssertEqual(metrics.revenue28d, 742.25, accuracy: 0.001)
        XCTAssertEqual(metrics.activeSubscriptions, 118)
        XCTAssertEqual(metrics.activeTrials, 24)
        XCTAssertEqual(metrics.newCustomers, 19)
        XCTAssertEqual(metrics.activeUsers, 920)
        XCTAssertEqual(metrics.currencyCode, "USD")
        XCTAssertEqual(metrics.currencySymbol, "$")
        XCTAssertNotNil(metrics.lastUpdatedAt)
    }

    func testParseOverviewIgnoresUnknownIDsAndMissingFields() throws {
        let json = """
        {
          "object": "overview_metrics",
          "metrics": [
            { "id": "mrr", "unit": "€", "value": 410 },
            { "id": "future_metric_v9", "unit": "%", "value": 99.9 },
            { "id": "churn_rate", "value": "3.2" },
            { "id": "active_trials", "value": null },
            { "id": "new_customers", "value": true },
            { "value": 500 },
            { "id": "active_subscriptions", "value": "42" }
          ]
        }
        """

        let metrics = try RevenueCatParser.parseOverview(
            from: Data(json.utf8),
            projectID: "proj_synthetic_2",
            projectName: "Fjord"
        )

        XCTAssertEqual(metrics.mrr, 410, accuracy: 0.001)
        XCTAssertEqual(metrics.revenue28d, 0, accuracy: 0.001)
        XCTAssertEqual(metrics.activeSubscriptions, 42)
        XCTAssertEqual(metrics.activeTrials, 0)
        XCTAssertEqual(metrics.newCustomers, 0)
        XCTAssertEqual(metrics.activeUsers, 0)
        XCTAssertEqual(metrics.currencyCode, "EUR")
        XCTAssertEqual(metrics.currencySymbol, "€")
    }

    func testParseOverviewWithMissingMetricsKeyReturnsZeros() throws {
        let json = """
        { "object": "overview_metrics" }
        """

        let metrics = try RevenueCatParser.parseOverview(
            from: Data(json.utf8),
            projectID: "proj_empty",
            projectName: "Tallies"
        )

        XCTAssertEqual(metrics.mrr, 0)
        XCTAssertEqual(metrics.activeSubscriptions, 0)
        XCTAssertEqual(metrics.currencyCode, "USD")
        XCTAssertEqual(metrics.currencySymbol, "$")
    }

    func testParseOverviewInvalidJSONThrowsDecodingFailed() {
        XCTAssertThrowsError(
            try RevenueCatParser.parseOverview(
                from: Data("not-json".utf8),
                projectID: "proj_bad",
                projectName: "Broken"
            )
        ) { error in
            guard case RevenueCatError.decodingFailed = error else {
                XCTFail("Expected decodingFailed, got \(error)")
                return
            }
        }
    }

    func testParseProjectsListAndPagination() throws {
        let json = """
        {
          "object": "list",
          "items": [
            { "id": "proj_a", "name": "Lumen", "created_at": 1700000000000 },
            { "id": "proj_b", "name": "  " },
            { "name": "MissingID" }
          ],
          "next_page": "/v2/projects?starting_after=proj_b"
        }
        """

        let parsed = try RevenueCatParser.parseProjects(from: Data(json.utf8))
        XCTAssertEqual(parsed.projects.count, 2)
        XCTAssertEqual(parsed.projects[0], RevenueCatProject(id: "proj_a", name: "Lumen"))
        XCTAssertEqual(parsed.projects[1], RevenueCatProject(id: "proj_b", name: "proj_b"))
        XCTAssertEqual(parsed.nextPage, "/v2/projects?starting_after=proj_b")
    }

    func testHTTP403ThrowsMissingOverviewPermissionError() {
        XCTAssertThrowsError(
            try RevenueCatParser.validateHTTPStatus(403, body: nil, projectName: "Lumen")
        ) { error in
            XCTAssertEqual(error as? RevenueCatError, .missingOverviewPermission(projectName: "Lumen"))
            let description = error.localizedDescription
            XCTAssertTrue(
                description.contains("key lacks charts_metrics:overview:read permission"),
                "Unexpected 403 message: \(description)"
            )
        }
    }

    func testHTTP401And429ErrorHandling() {
        XCTAssertThrowsError(try RevenueCatParser.validateHTTPStatus(401, body: nil)) { error in
            XCTAssertEqual(error as? RevenueCatError, .unauthorized)
        }

        XCTAssertThrowsError(
            try RevenueCatParser.validateHTTPStatus(429, body: nil, retryAfterHeader: "30")
        ) { error in
            XCTAssertEqual(error as? RevenueCatError, .rateLimited(retryAfterSeconds: 30))
        }
    }

    func testKeyValidationAndMaskingNeverExposesFullSecret() {
        let valid = RevenueCatKeyEntry(label: "Studio", secretKey: "sk_test_synthetic_9876")
        XCTAssertTrue(valid.isValidFormat)
        XCTAssertEqual(valid.maskedKey, "sk_••••9876")
        XCTAssertFalse(valid.maskedKey.contains("synthetic"))

        let invalid = RevenueCatKeyEntry(label: "Bad", secretKey: "pk_not_a_secret")
        XCTAssertFalse(invalid.isValidFormat)
    }
}
