import CoreGraphics
import XCTest

final class EdgeTabLayoutTests: XCTestCase {
    private let screen = CGRect(x: 0, y: 0, width: 1512, height: 982)
    private let visible = CGRect(x: 0, y: 0, width: 1512, height: 950) // below a 32 pt menu bar

    func testRightEdgeTabIsFlushWithScreenEdge() {
        let frame = EdgeTabLayout.tabFrame(screenFrame: screen, visibleFrame: visible, side: .right)
        XCTAssertEqual(frame.maxX, screen.maxX)
        XCTAssertEqual(frame.width, EdgeTabLayout.tabSize.width)
        XCTAssertEqual(frame.midY, visible.midY, accuracy: 0.001)
    }

    func testLeftEdgeTabIsFlushWithLeftEdge() {
        let frame = EdgeTabLayout.tabFrame(screenFrame: screen, visibleFrame: visible, side: .left)
        XCTAssertEqual(frame.minX, screen.minX)
        XCTAssertEqual(frame.midY, visible.midY, accuracy: 0.001)
    }

    func testTabShrinksOnShortScreens() {
        let short = CGRect(x: 0, y: 0, width: 800, height: 300)
        let frame = EdgeTabLayout.tabFrame(screenFrame: short, visibleFrame: short, side: .right)
        XCTAssertLessThanOrEqual(frame.height, short.height - EdgeTabLayout.screenMargin * 2)
        XCTAssertGreaterThanOrEqual(frame.minY, short.minY)
    }

    func testMirrorTransformFlipsOnlyTheLeftSide() {
        let point = CGPoint(x: 10, y: 40)
        XCTAssertEqual(point.applying(EdgeTabLayout.mirrorTransform(side: .right, width: 86)), point)
        let mirrored = point.applying(EdgeTabLayout.mirrorTransform(side: .left, width: 86))
        XCTAssertEqual(mirrored.x, 76, accuracy: 1e-9)
        XCTAssertEqual(mirrored.y, 40, accuracy: 1e-9)
    }

    func testMirrorTransformIsAnInvolution() {
        let t = EdgeTabLayout.mirrorTransform(side: .left, width: 86)
        let p = CGPoint(x: 23, y: 7)
        let twice = p.applying(t).applying(t)
        XCTAssertEqual(twice.x, p.x, accuracy: 1e-9)
        XCTAssertEqual(twice.y, p.y, accuracy: 1e-9)
    }

    func testBubbleSitsOnTheInnerSideOfTheTab() {
        let size = CGSize(width: EdgeTabLayout.bubbleWidth, height: EdgeTabLayout.bubbleHeight)
        let rightTab = EdgeTabLayout.tabFrame(screenFrame: screen, visibleFrame: visible, side: .right)
        let right = EdgeTabLayout.bubbleFrame(tabFrame: rightTab, bubbleSize: size, side: .right, visibleFrame: visible)
        XCTAssertEqual(right.maxX, rightTab.minX - EdgeTabLayout.bubbleGap, accuracy: 1e-9)
        XCTAssertEqual(right.midY, rightTab.midY, accuracy: 1e-9)

        let leftTab = EdgeTabLayout.tabFrame(screenFrame: screen, visibleFrame: visible, side: .left)
        let left = EdgeTabLayout.bubbleFrame(tabFrame: leftTab, bubbleSize: size, side: .left, visibleFrame: visible)
        XCTAssertEqual(left.minX, leftTab.maxX + EdgeTabLayout.bubbleGap, accuracy: 1e-9)
    }

    func testBubbleIsClampedToVisibleFrameAndTailStillPointsAtTab() {
        let size = CGSize(width: EdgeTabLayout.bubbleWidth, height: EdgeTabLayout.bubbleHeight)
        let low = CGRect(x: 1400, y: 20, width: 86, height: 100) // tab near the bottom
        let frame = EdgeTabLayout.bubbleFrame(tabFrame: low, bubbleSize: size, side: .right, visibleFrame: visible)
        XCTAssertGreaterThanOrEqual(frame.minY, visible.minY + EdgeTabLayout.screenMargin)
        let tail = EdgeTabLayout.tailOffsetFromTop(bubbleFrame: frame, tabFrame: low)
        XCTAssertEqual(frame.maxY - tail, low.midY, accuracy: 26) // within the clamp inset of the tab's center
        XCTAssertGreaterThan(tail, 0)
        XCTAssertLessThan(tail, frame.height)
    }

    func testEdgeSideProperties() {
        XCTAssertFalse(EdgeSide.right.isMirrored)
        XCTAssertTrue(EdgeSide.left.isMirrored)
        XCTAssertEqual(EdgeSide.right.opposite, .left)
        XCTAssertEqual(EdgeSide(rawValue: "left"), .left)
        XCTAssertNil(EdgeSide(rawValue: "top"))
    }
}
