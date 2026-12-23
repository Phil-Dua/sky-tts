import CoreGraphics
import XCTest
@testable import SkyTTSCore

final class CaptureRegionTests: XCTestCase {
    func testPrimaryDisplayAppKitToCGConversion() {
        // Primary 1440x900. A 100x50 rect at AppKit (20, 30) sits near the bottom-left.
        let appKit = CGRect(x: 20, y: 30, width: 100, height: 50)
        let cg = CaptureRegionMath.appKitRectToCGGlobal(appKit, primaryMaxY: 900)

        XCTAssertEqual(cg.origin.x, 20)
        XCTAssertEqual(cg.origin.y, 820) // 900 - 30 - 50
        XCTAssertEqual(cg.width, 100)
        XCTAssertEqual(cg.height, 50)
    }

    func testRoundTripConversion() {
        let original = CGRect(x: -200, y: 940, width: 80, height: 40)
        let cg = CaptureRegionMath.appKitRectToCGGlobal(original, primaryMaxY: 900)
        let back = CaptureRegionMath.cgGlobalRectToAppKit(cg, primaryMaxY: 900)
        XCTAssertEqual(back, original)
    }

    func testSecondaryDisplayAbovePrimaryUsesNegativeCGY() {
        // Secondary 800x600 sitting above a 900-tall primary: AppKit origin y = 900.
        let displays = [
            DisplayGeometry(displayID: 1, appKitFrame: CGRect(x: 0, y: 0, width: 1440, height: 900), backingScaleFactor: 2),
            DisplayGeometry(displayID: 2, appKitFrame: CGRect(x: 0, y: 900, width: 800, height: 600), backingScaleFactor: 2)
        ]
        let primaryMaxY = CaptureRegionMath.primaryMaxY(displays: displays)
        XCTAssertEqual(primaryMaxY, 900)

        // Top-left 50x20 of the secondary display in AppKit: y = 900+600-20 = 1480
        let appKit = CGRect(x: 10, y: 1480, width: 50, height: 20)
        let cg = CaptureRegionMath.appKitRectToCGGlobal(appKit, primaryMaxY: primaryMaxY)
        XCTAssertEqual(cg.origin.y, -600)

        let displayCGFrame = CGRect(x: 0, y: -600, width: 800, height: 600)
        let local = CaptureRegionMath.displayLocalSourceRect(cgGlobalRect: cg, displayCGFrame: displayCGFrame)
        XCTAssertEqual(local.origin.x, 10)
        XCTAssertEqual(local.origin.y, 0)
    }

    func testSecondaryDisplayToTheLeftHasNegativeX() {
        let displays = [
            DisplayGeometry(displayID: 1, appKitFrame: CGRect(x: 0, y: 0, width: 1440, height: 900), backingScaleFactor: 2),
            DisplayGeometry(displayID: 3, appKitFrame: CGRect(x: -1280, y: 100, width: 1280, height: 800), backingScaleFactor: 1)
        ]
        let region = CGRect(x: -1200, y: 200, width: 100, height: 40)
        let display = CaptureRegionMath.displayContaining(appKitRect: region, displays: displays)
        XCTAssertEqual(display?.displayID, 3)

        let cg = CaptureRegionMath.appKitRectToCGGlobal(region, primaryMaxY: 900)
        XCTAssertEqual(cg.origin.x, -1200)
        XCTAssertEqual(cg.origin.y, 660) // 900 - 200 - 40

        let displayCGFrame = CGRect(x: -1280, y: 0, width: 1280, height: 800)
        // Left display AppKit y=100 height=800 => top is 900, CG origin y = 0.
        let local = CaptureRegionMath.displayLocalSourceRect(cgGlobalRect: cg, displayCGFrame: displayCGFrame)
        XCTAssertEqual(local.origin.x, 80)
        XCTAssertEqual(local.origin.y, 660)
    }

    func testClampKeepsSelectionOnOneDisplay() {
        let display = CGRect(x: 0, y: 0, width: 1000, height: 800)
        let overflow = CGRect(x: 950, y: 10, width: 80, height: 40)
        let clamped = CaptureRegionMath.clamp(overflow, to: display)
        XCTAssertEqual(clamped, CGRect(x: 950, y: 10, width: 50, height: 40))
    }

    func testPixelSizeUsesBackingScale() {
        let pixels = CaptureRegionMath.pixelSize(pointSize: CGSize(width: 100, height: 40), scale: 2)
        XCTAssertEqual(pixels.width, 200)
        XCTAssertEqual(pixels.height, 80)
    }

    func testSelectedRegionMinimumSize() {
        let small = SelectedRegion(displayID: 1, appKitGlobalRect: CGRect(x: 0, y: 0, width: 10, height: 10))
        let large = SelectedRegion(displayID: 1, appKitGlobalRect: CGRect(x: 0, y: 0, width: 40, height: 30))
        XCTAssertFalse(small.isLargeEnough)
        XCTAssertTrue(large.isLargeEnough)
    }
}
