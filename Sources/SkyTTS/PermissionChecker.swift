import CoreGraphics
import Foundation

enum ScreenRecordingPermission {
    /// Checks current Screen Recording authorization without prompting.
    static var isGranted: Bool {
        CGPreflightScreenCaptureAccess()
    }

    /// Asks macOS to show the Screen Recording prompt when the system still allows it.
    /// This does not grant permission; the user must approve it.
    @discardableResult
    static func requestFromSystem() -> Bool {
        CGRequestScreenCaptureAccess()
    }
}
