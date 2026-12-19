import CoreGraphics
import XCTest

final class EdgeNubTests: XCTestCase {
    func testDialDetectionIsAPureFunctionOverBundleIDs() {
        XCTAssertTrue(DialPresence.isRunning(bundleIDs: ["com.apple.finder", "io.github.benjagc2002.dial"]))
        XCTAssertFalse(DialPresence.isRunning(bundleIDs: ["com.apple.finder", nil, "io.github.benjagc2002.indiemrr"]))
        XCTAssertFalse(DialPresence.isRunning(bundleIDs: []))
    }

    func testToggleOffAlwaysWinsAndDialHidesTheNub() {
        XCTAssertTrue(DialPresence.nubVisible(userEnabled: true, dialRunning: false))
        XCTAssertFalse(DialPresence.nubVisible(userEnabled: true, dialRunning: true))
        XCTAssertFalse(DialPresence.nubVisible(userEnabled: false, dialRunning: false))
        XCTAssertFalse(DialPresence.nubVisible(userEnabled: false, dialRunning: true))
    }

    func testGeometryInterpolatesBetweenNubAndOpen() {
        let c = EdgeNubMetrics.collapsed, o = EdgeNubMetrics.open
        XCTAssertEqual(c.radius, 9); XCTAssertEqual(c.fillet, 12)
        XCTAssertEqual(o.radius, 124); XCTAssertEqual(o.fillet, 24)
        XCTAssertEqual(c.mixed(with: o, 0), c)
        XCTAssertEqual(c.mixed(with: o, 1), o)
        let mid = c.mixed(with: o, 0.5)
        XCTAssertEqual(mid.radius, 66.5, accuracy: 1e-9)
        XCTAssertEqual(mid.fillet, 18, accuracy: 1e-9)
        // A spring overshoot grows the radius but never the fillet past its target.
        XCTAssertGreaterThan(c.mixed(with: o, 1.1).radius, o.radius)
        XCTAssertEqual(c.mixed(with: o, 1.1).fillet, o.fillet, accuracy: 1e-9)
    }

    func testHotZoneOpensOnlyOnTheThinEdgeStrip() {
        let e = EdgeNubMetrics.edgePoint(side: .right)
        XCTAssertTrue(EdgeNubMetrics.pointerHits(CGPoint(x: e.x - 3, y: e.y), open: false))
        XCTAssertTrue(EdgeNubMetrics.pointerHits(CGPoint(x: e.x - 6, y: e.y + 70), open: false))
        XCTAssertFalse(EdgeNubMetrics.pointerHits(CGPoint(x: e.x - 7, y: e.y), open: false))
        XCTAssertFalse(EdgeNubMetrics.pointerHits(CGPoint(x: e.x - 3, y: e.y + 71), open: false))
        XCTAssertFalse(EdgeNubMetrics.pointerHits(CGPoint(x: e.x + 1, y: e.y), open: false))
    }

    func testOpenSilhouetteKeepsItOpen() {
        let e = EdgeNubMetrics.edgePoint(side: .right)
        XCTAssertTrue(EdgeNubMetrics.pointerHits(CGPoint(x: e.x - 100, y: e.y), open: true))
        XCTAssertFalse(EdgeNubMetrics.pointerHits(CGPoint(x: e.x - 140, y: e.y), open: true))
        XCTAssertFalse(EdgeNubMetrics.pointerHits(CGPoint(x: e.x - 20, y: e.y - 148), open: true))
    }

    func testLeftEdgeMirrorsTheHitTest() {
        let e = EdgeNubMetrics.edgePoint(side: .left)
        XCTAssertEqual(e.x, 0)
        XCTAssertTrue(EdgeNubMetrics.pointerHits(CGPoint(x: e.x + 3, y: e.y), open: false, side: .left))
        XCTAssertFalse(EdgeNubMetrics.pointerHits(CGPoint(x: e.x + 7, y: e.y), open: false, side: .left))
        XCTAssertTrue(EdgeNubMetrics.pointerHits(CGPoint(x: e.x + 100, y: e.y), open: true, side: .left))
        XCTAssertFalse(EdgeNubMetrics.pointerHits(CGPoint(x: e.x + 140, y: e.y), open: true, side: .left))
    }

    func testPanelSitsFlushAndDefaultsSeventyPercentDown() {
        let screen = CGRect(x: 0, y: 0, width: 1500, height: 1000)
        let size = EdgeNubMetrics.windowSize
        let right = EdgeNubMetrics.panelFrame(screenFrame: screen, side: .right, verticalPosition: 0.7)
        XCTAssertEqual(right.maxX, screen.maxX)
        XCTAssertEqual(EdgeNubMetrics.panelFrame(screenFrame: screen, side: .left, verticalPosition: 0.7).minX, 0)
        // Centre is below the middle of the screen (AppKit y grows upward).
        XCTAssertLessThan(right.midY, screen.midY)
        let free = screen.height - size.height - 16
        XCTAssertEqual(screen.maxY - right.midY, 8 + size.height / 2 + free * 0.7, accuracy: 1e-9)
        let top = EdgeNubMetrics.panelFrame(screenFrame: screen, side: .right, verticalPosition: -3)
        XCTAssertEqual(top.maxY, screen.maxY - 8, accuracy: 1e-9)
        let short = EdgeNubMetrics.panelFrame(screenFrame: CGRect(x: 0, y: 0, width: 800, height: 200),
                                              side: .right, verticalPosition: 0.7)
        XCTAssertFalse(short.origin.y.isNaN)
    }

    func testContentFadesInAfterFortyFivePercent() {
        XCTAssertEqual(EdgeNubMetrics.contentProgress(open: 0.3), 0)
        XCTAssertEqual(EdgeNubMetrics.contentProgress(open: 0.45), 0)
        XCTAssertEqual(EdgeNubMetrics.contentProgress(open: 1), 1)
        XCTAssertEqual(EdgeNubMetrics.contentProgress(open: 0.725), 0.5, accuracy: 1e-9)
    }

    func testLitDotsAndCriticalAlert() {
        XCTAssertEqual(EdgeNubMetrics.litDots(fraction: nil), 0)
        XCTAssertEqual(EdgeNubMetrics.litDots(fraction: 0.51), 5)
        XCTAssertEqual(EdgeNubMetrics.litDots(fraction: 4), 10)
        XCTAssertEqual(EdgeNubMetrics.litDots(fraction: .nan), 0)
        let demo = DemoData.snapshot()
        XCTAssertFalse(NubAlert.isCritical(snapshot: demo))
        XCTAssertTrue(NubAlert.isCritical(snapshot: demo, errorMessage: "boom"))
        XCTAssertFalse(NubAlert.isCritical(snapshot: .unconfigured(), errorMessage: "boom"))
    }
}
