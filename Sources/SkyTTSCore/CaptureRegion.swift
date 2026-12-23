import CoreGraphics
import Foundation

/// Geometry for one display, using AppKit global coordinates (origin at the
/// bottom-left of the primary display, Y increasing upward).
public struct DisplayGeometry: Equatable, Sendable {
    public var displayID: UInt32
    public var appKitFrame: CGRect
    public var backingScaleFactor: Double

    public init(displayID: UInt32, appKitFrame: CGRect, backingScaleFactor: Double) {
        self.displayID = displayID
        self.appKitFrame = appKitFrame
        self.backingScaleFactor = backingScaleFactor
    }
}

/// A user-selected capture rectangle stored in AppKit global coordinates.
public struct SelectedRegion: Equatable, Sendable {
    public var displayID: UInt32
    public var appKitGlobalRect: CGRect

    public init(displayID: UInt32, appKitGlobalRect: CGRect) {
        self.displayID = displayID
        self.appKitGlobalRect = appKitGlobalRect
    }

    public var isLargeEnough: Bool {
        appKitGlobalRect.width >= 20 && appKitGlobalRect.height >= 20
    }
}

public enum CaptureRegionMath {
    /// Primary display is the one whose AppKit origin is (0, 0). Fallback is the
    /// first display, then a provided default height.
    public static func primaryMaxY(displays: [DisplayGeometry], fallbackHeight: Double = 0) -> Double {
        if let primary = displays.first(where: { $0.appKitFrame.origin == .zero }) {
            return primary.appKitFrame.maxY
        }
        if let first = displays.first {
            return first.appKitFrame.maxY
        }
        return fallbackHeight
    }

    /// Convert an AppKit global rect (Y up) into Core Graphics / ScreenCaptureKit
    /// global display space (origin at the top-left of the primary display, Y down).
    public static func appKitRectToCGGlobal(_ rect: CGRect, primaryMaxY: Double) -> CGRect {
        CGRect(
            x: rect.origin.x,
            y: primaryMaxY - rect.origin.y - rect.height,
            width: rect.width,
            height: rect.height
        )
    }

    public static func cgGlobalRectToAppKit(_ rect: CGRect, primaryMaxY: Double) -> CGRect {
        CGRect(
            x: rect.origin.x,
            y: primaryMaxY - rect.origin.y - rect.height,
            width: rect.width,
            height: rect.height
        )
    }

    /// ScreenCaptureKit `sourceRect` is in points relative to the captured display,
    /// origin at the display's top-left.
    public static func displayLocalSourceRect(
        cgGlobalRect: CGRect,
        displayCGFrame: CGRect
    ) -> CGRect {
        CGRect(
            x: cgGlobalRect.origin.x - displayCGFrame.origin.x,
            y: cgGlobalRect.origin.y - displayCGFrame.origin.y,
            width: cgGlobalRect.width,
            height: cgGlobalRect.height
        )
    }

    public static func clamp(_ rect: CGRect, to bounds: CGRect) -> CGRect {
        let intersection = rect.intersection(bounds)
        if intersection.isNull || intersection.isEmpty {
            return .zero
        }
        return intersection
    }

    public static func displayContaining(
        appKitRect: CGRect,
        displays: [DisplayGeometry]
    ) -> DisplayGeometry? {
        let center = CGPoint(x: appKitRect.midX, y: appKitRect.midY)
        if let match = displays.first(where: { $0.appKitFrame.contains(center) }) {
            return match
        }

        return displays.max { lhs, rhs in
            lhs.appKitFrame.intersection(appKitRect).area < rhs.appKitFrame.intersection(appKitRect).area
        }
    }

    public static func pixelSize(pointSize: CGSize, scale: Double) -> (width: Int, height: Int) {
        let width = max(1, Int((pointSize.width * scale).rounded()))
        let height = max(1, Int((pointSize.height * scale).rounded()))
        return (width, height)
    }
}

private extension CGRect {
    var area: CGFloat { max(0, width) * max(0, height) }
}
