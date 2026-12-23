import AppKit
import CoreGraphics
import Foundation
import ScreenCaptureKit
import SkyTTSCore

enum ScreenCaptureError: LocalizedError {
    case noDisplays
    case displayNotFound
    case emptyRegion
    case permissionDenied
    case captureFailed(String)

    var errorDescription: String? {
        switch self {
        case .noDisplays:
            return "No shareable displays were found."
        case .displayNotFound:
            return "The display for the selected area is no longer available."
        case .emptyRegion:
            return "The selected area is empty or outside the current displays."
        case .permissionDenied:
            return "Screen Recording permission is not granted."
        case .captureFailed(let message):
            return message
        }
    }
}

enum ScreenCapturer {
    static func currentDisplays() -> [DisplayGeometry] {
        NSScreen.screens.compactMap { screen in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
                return nil
            }
            return DisplayGeometry(
                displayID: number.uint32Value,
                appKitFrame: screen.frame,
                backingScaleFactor: Double(screen.backingScaleFactor)
            )
        }
    }

    static func capture(region: SelectedRegion) async throws -> CGImage {
        // Do not hard-fail on CGPreflightScreenCaptureAccess alone. After an
        // ad-hoc rebuild, preflight can stay false even when ScreenCaptureKit
        // can still see the current Settings grant, or the reverse. Capture
        // itself is the authoritative check and does not grant permission.
        let displays = currentDisplays()
        guard !displays.isEmpty else { throw ScreenCaptureError.noDisplays }

        let content: SCShareableContent
        do {
            content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        } catch {
            if !ScreenRecordingPermission.isGranted {
                throw ScreenCaptureError.permissionDenied
            }
            throw ScreenCaptureError.captureFailed(error.localizedDescription)
        }

        guard let scDisplay = content.displays.first(where: { $0.displayID == region.displayID })
                ?? content.displays.first else {
            throw ScreenCaptureError.displayNotFound
        }

        let primaryMaxY = CaptureRegionMath.primaryMaxY(displays: displays)
        let cgGlobal = CaptureRegionMath.appKitRectToCGGlobal(region.appKitGlobalRect, primaryMaxY: primaryMaxY)
        var local = CaptureRegionMath.displayLocalSourceRect(cgGlobalRect: cgGlobal, displayCGFrame: scDisplay.frame)
        local = CaptureRegionMath.clamp(local, to: CGRect(origin: .zero, size: scDisplay.frame.size))
        guard local.width >= 2, local.height >= 2 else {
            throw ScreenCaptureError.emptyRegion
        }

        let scale = displays.first(where: { $0.displayID == scDisplay.displayID })?.backingScaleFactor
            ?? Double(NSScreen.main?.backingScaleFactor ?? 2)
        let pixels = CaptureRegionMath.pixelSize(pointSize: local.size, scale: scale)

        let ownBundleID = Bundle.main.bundleIdentifier
        let ownWindows = content.windows.filter { window in
            window.owningApplication?.bundleIdentifier == ownBundleID
        }

        let filter = SCContentFilter(display: scDisplay, excludingWindows: ownWindows)
        let configuration = SCStreamConfiguration()
        configuration.sourceRect = local
        configuration.width = pixels.width
        configuration.height = pixels.height
        configuration.showsCursor = false
        configuration.captureResolution = .best
        configuration.pixelFormat = kCVPixelFormatType_32BGRA

        do {
            return try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
        } catch {
            throw ScreenCaptureError.captureFailed(error.localizedDescription)
        }
    }
}
