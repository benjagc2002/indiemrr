import Foundation
import XCTest

private struct StubKeychain: APIKeyStoring {
    var entries: [RevenueCatKeyEntry]
    func save(_ keys: [RevenueCatKeyEntry]) throws {}
    func load() throws -> [RevenueCatKeyEntry] { entries }
    func delete() throws {}
}

@MainActor
final class HeadlessRefreshTests: XCTestCase {
    private let goodKey = "sk_good_key_0001"
    private let badKey = "sk_bad_key_0002"
    private var dir: URL!

    override func setUp() async throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("headless-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        StubURLProtocol.handler = nil
        try? FileManager.default.removeItem(at: dir)
    }

    private func install(failingKeys: Set<String>) {
        let bad = failingKeys
        StubURLProtocol.handler = { request in
            let auth = request.value(forHTTPHeaderField: "Authorization") ?? ""
            let path = request.url?.path ?? ""
            if bad.contains(where: { auth.contains($0) }) { return (403, "{}") }
            if path.hasSuffix("/metrics/overview") {
                return (200, """
                { "object": "overview_metrics", "metrics": [
                  { "id": "mrr", "name": "MRR", "unit": "$", "value": 100.0 },
                  { "id": "revenue", "name": "Revenue", "unit": "$", "value": 200.0 },
                  { "id": "active_subscriptions", "name": "Subs", "unit": "#", "value": 5 },
                  { "id": "active_trials", "name": "Trials", "unit": "#", "value": 1 },
                  { "id": "new_customers", "name": "New", "unit": "#", "value": 2 },
                  { "id": "active_users", "name": "Users", "unit": "#", "value": 9 }
                ] }
                """)
            }
            return (200, #"{ "items": [ { "id": "proj_good", "name": "Good" } ] }"#)
        }
    }

    private func makeStore(keys: [String]) -> (MetricsStore, SnapshotStore, SnapshotStore) {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        let primary = SnapshotStore(fileURL: dir.appendingPathComponent("group/snapshot.json"))
        let mirror = SnapshotStore(fileURL: dir.appendingPathComponent("mirror/snapshot.json"))
        let suite = UserDefaults(suiteName: "indiemrr.headless.\(UUID().uuidString)")!
        let store = MetricsStore(
            keychain: StubKeychain(entries: keys.map { RevenueCatKeyEntry(secretKey: $0) }),
            client: RevenueCatClient(session: URLSession(configuration: config)),
            historyStore: MRRHistoryStore(fileURL: dir.appendingPathComponent("history.json")),
            snapshotStore: primary,
            companionStore: mirror,
            defaults: suite,
            isDemoMode: false,
            startBackgroundTimers: false
        )
        return (store, primary, mirror)
    }

    func testRequestedOnlyWithFlag() {
        XCTAssertTrue(HeadlessRefresh.isRequested(arguments: ["IndieMRR", "-refreshSnapshot"]))
        XCTAssertFalse(HeadlessRefresh.isRequested(arguments: ["IndieMRR", "-demo", "YES"]))
    }

    func testSuccessWritesBothSnapshotsAndExitsZero() async throws {
        install(failingKeys: [])
        let (store, primary, mirror) = makeStore(keys: [goodKey])
        let code = await HeadlessRefresh.run(store: store)
        XCTAssertEqual(code, 0)
        XCTAssertEqual(primary.load()?.totalMRR ?? 0, 100, accuracy: 0.001)
        XCTAssertEqual(mirror.load()?.totalMRR ?? 0, 100, accuracy: 0.001)
    }

    func testPartialKeyFailureStillWritesSnapshotAndExitsZero() async throws {
        install(failingKeys: [badKey])
        let (store, primary, _) = makeStore(keys: [badKey, goodKey])
        let code = await HeadlessRefresh.run(store: store)
        XCTAssertEqual(code, 0)
        let snap = try XCTUnwrap(primary.load())
        XCTAssertEqual(snap.totalMRR, 100, accuracy: 0.001)
        XCTAssertNotNil(snap.lastError, "partial failure is surfaced in the snapshot")
    }

    func testEveryKeyFailingExitsOneAndKeepsPreviousSnapshot() async throws {
        install(failingKeys: [badKey])
        let (store, primary, mirror) = makeStore(keys: [badKey])
        let code = await HeadlessRefresh.run(store: store)
        XCTAssertEqual(code, 1)
        XCTAssertNil(primary.load()?.lastUpdated)
        XCTAssertNil(mirror.load())
    }

    func testNoKeysExitsOne() async {
        install(failingKeys: [])
        let (store, _, _) = makeStore(keys: [])
        let code = await HeadlessRefresh.run(store: store)
        XCTAssertEqual(code, 1)
    }
}
