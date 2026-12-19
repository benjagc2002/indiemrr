import Foundation
import XCTest

/// Serves canned responses keyed by the Bearer token, so each "key" can succeed or fail independently.
final class StubURLProtocol: URLProtocol {
    nonisolated(unsafe) static var handler: (@Sendable (URLRequest) -> (Int, String))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let (status, body) = Self.handler?(request) ?? (500, "{}")
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

final class RevenueCatClientPartialFailureTests: XCTestCase {
    private let goodKey = "sk_good_key_0001"
    private let badKey = "sk_bad_key_0002"

    override func tearDown() {
        StubURLProtocol.handler = nil
        super.tearDown()
    }

    private func makeClient() -> RevenueCatClient {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        return RevenueCatClient(session: URLSession(configuration: config))
    }

    private func keys(_ secrets: String...) -> [RevenueCatKeyEntry] {
        secrets.map { RevenueCatKeyEntry(secretKey: $0) }
    }

    private static let overviewJSON = """
    { "object": "overview_metrics", "metrics": [
      { "id": "mrr", "name": "MRR", "unit": "$", "value": 100.0 },
      { "id": "revenue", "name": "Revenue", "unit": "$", "value": 200.0 },
      { "id": "active_subscriptions", "name": "Subs", "unit": "#", "value": 5 },
      { "id": "active_trials", "name": "Trials", "unit": "#", "value": 1 },
      { "id": "new_customers", "name": "New", "unit": "#", "value": 2 },
      { "id": "active_users", "name": "Users", "unit": "#", "value": 9 }
    ] }
    """

    private func install(goodKeyOverviewStatus: Int = 200, badKeyProjectsStatus: Int = 403) {
        let good = goodKey, bad = badKey
        StubURLProtocol.handler = { request in
            let auth = request.value(forHTTPHeaderField: "Authorization") ?? ""
            let path = request.url?.path ?? ""
            if auth.contains(bad) {
                return (badKeyProjectsStatus, "{}")
            }
            if auth.contains(good) {
                if path.hasSuffix("/metrics/overview") {
                    return (goodKeyOverviewStatus, Self.overviewJSON)
                }
                return (200, #"{ "items": [ { "id": "proj_good", "name": "Good" } ] }"#)
            }
            return (401, "{}")
        }
    }

    func testOneGoodKeyAndOneForbiddenKeyAggregatesGoodAndWarns() async throws {
        install()
        let result = try await makeClient().fetchAllProjectMetrics(keys: keys(badKey, goodKey))

        XCTAssertEqual(result.projects.map(\.projectID), ["proj_good"])
        XCTAssertEqual(result.projects.first?.mrr ?? 0, 100, accuracy: 0.001)
        let warning = try XCTUnwrap(result.warning)
        XCTAssertTrue(warning.contains("1 key failed"), warning)
        XCTAssertTrue(warning.contains("charts_metrics:overview:read"), warning)
        XCTAssertFalse(warning.contains(badKey), "warning must not leak keys")
        XCTAssertFalse(warning.contains(goodKey), "warning must not leak keys")
    }

    func testOverviewFailureOfOneProjectKeepsOthers() async throws {
        let good = goodKey
        StubURLProtocol.handler = { request in
            let path = request.url?.path ?? ""
            if path.hasSuffix("/metrics/overview") {
                return path.contains("proj_b") ? (403, "{}") : (200, Self.overviewJSON)
            }
            _ = good
            return (200, #"{ "items": [ { "id": "proj_a", "name": "A" }, { "id": "proj_b", "name": "B" } ] }"#)
        }
        let result = try await makeClient().fetchAllProjectMetrics(keys: keys(goodKey))

        XCTAssertEqual(result.projects.map(\.projectID), ["proj_a"])
        XCTAssertNotNil(result.warning)
    }

    func testAllKeysFailingStillThrows() async {
        install(badKeyProjectsStatus: 403)
        do {
            _ = try await makeClient().fetchAllProjectMetrics(keys: keys(badKey))
            XCTFail("expected an error when every key fails")
        } catch {
            XCTAssertTrue(error is RevenueCatError, "\(error)")
        }
    }

    func testAllOverviewsFailingStillThrows() async {
        install(goodKeyOverviewStatus: 403)
        do {
            _ = try await makeClient().fetchAllProjectMetrics(keys: keys(goodKey))
            XCTFail("expected an error when every project fails")
        } catch {
            XCTAssertEqual(error as? RevenueCatError, .missingOverviewPermission(projectName: "Good"))
        }
    }

    func testAllSucceedingHasNoWarning() async throws {
        install()
        let result = try await makeClient().fetchAllProjectMetrics(keys: keys(goodKey))
        XCTAssertEqual(result.projects.count, 1)
        XCTAssertNil(result.warning)
    }

    func testProjectSeenByTwoKeysFallsBackToTheKeyWithPermission() async throws {
        let limited = "sk_limited_key_0003", good = goodKey
        StubURLProtocol.handler = { request in
            let auth = request.value(forHTTPHeaderField: "Authorization") ?? ""
            let path = request.url?.path ?? ""
            if path.hasSuffix("/metrics/overview") {
                if auth.contains(limited) { return (403, "{}") }
                if auth.contains(good) { return (200, Self.overviewJSON) }
                return (401, "{}")
            }
            return (200, #"{ "items": [ { "id": "proj_shared", "name": "Shared" } ] }"#)
        }
        // The key without charts permission comes first and lists the project too.
        let result = try await makeClient().fetchAllProjectMetrics(keys: keys(limited, goodKey))

        XCTAssertEqual(result.projects.map(\.projectID), ["proj_shared"])
        XCTAssertEqual(result.projects.first?.mrr ?? 0, 100, accuracy: 0.001)
        XCTAssertNil(result.warning)
    }
}
