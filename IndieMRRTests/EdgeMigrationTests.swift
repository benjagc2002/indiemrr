import XCTest

final class EdgeMigrationTests: XCTestCase {
    private func freshDefaults(_ name: String = #function) -> UserDefaults {
        let d = UserDefaults(suiteName: "indiemrr.tests.\(name)")!
        d.removePersistentDomain(forName: "indiemrr.tests.\(name)")
        return d
    }

    private var key: String { EdgeConfiguration.storageKey(prefix: EdgeConfiguration.indieMRRPrefix) }

    func testFirstRunLandsBottomLeftSizeMEnabled() {
        let d = freshDefaults()
        EdgeConfiguration.seedIndieMRRDefaults(in: d)
        let c = EdgeConfiguration.load(from: d, prefix: EdgeConfiguration.indieMRRPrefix)
        XCTAssertEqual(c.placement, .bottomLeft)
        XCTAssertEqual(c.size, .medium)
        XCTAssertTrue(c.enabled)
    }

    func testOldOffSwitchBecomesDisabledAndIsRemoved() {
        let d = freshDefaults()
        d.set(false, forKey: EdgeConfiguration.indieMRRLegacyEnabledKey)
        d.set("left", forKey: "indiemrr.edgeSide")
        d.set(0.3, forKey: "indiemrr.edgeTabPosition")
        EdgeConfiguration.seedIndieMRRDefaults(in: d)
        let c = EdgeConfiguration.load(from: d, prefix: EdgeConfiguration.indieMRRPrefix,
                                       legacyEnabledKey: EdgeConfiguration.indieMRRLegacyEnabledKey)
        XCTAssertFalse(c.enabled)
        XCTAssertEqual(c.placement, .bottomLeft)
        XCTAssertNil(d.object(forKey: EdgeConfiguration.indieMRRLegacyEnabledKey))
        XCTAssertNil(d.object(forKey: "indiemrr.edgeSide"))
        XCTAssertNil(d.object(forKey: "indiemrr.edgeTabPosition"))
    }

    func testOldOnSwitchStaysEnabled() {
        let d = freshDefaults()
        d.set(true, forKey: EdgeConfiguration.indieMRRLegacyEnabledKey)
        EdgeConfiguration.seedIndieMRRDefaults(in: d)
        XCTAssertTrue(EdgeConfiguration.load(from: d, prefix: EdgeConfiguration.indieMRRPrefix).enabled)
    }

    func testExistingChoiceIsNeverOverwritten() {
        let d = freshDefaults()
        EdgeConfiguration(placement: .notch, size: .large, enabled: false)
            .save(to: d, prefix: EdgeConfiguration.indieMRRPrefix)
        d.set(true, forKey: EdgeConfiguration.indieMRRLegacyEnabledKey)
        EdgeConfiguration.seedIndieMRRDefaults(in: d)
        let c = EdgeConfiguration.load(from: d, prefix: EdgeConfiguration.indieMRRPrefix)
        XCTAssertEqual(c.placement, .notch)
        XCTAssertEqual(c.size, .large)
        XCTAssertFalse(c.enabled)
    }

    func testSeedingTwiceIsStable() {
        let d = freshDefaults()
        d.set(false, forKey: EdgeConfiguration.indieMRRLegacyEnabledKey)
        EdgeConfiguration.seedIndieMRRDefaults(in: d)
        EdgeConfiguration.seedIndieMRRDefaults(in: d)
        XCTAssertFalse(EdgeConfiguration.load(from: d, prefix: EdgeConfiguration.indieMRRPrefix).enabled)
    }
}
