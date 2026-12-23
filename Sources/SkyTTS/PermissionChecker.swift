import CoreGraphics
import Foundation

enum ScreenRecordingPermission {
    /// Checks current Screen Recording authorization without prompting.
    ///
    /// For ad-hoc signed local builds, TCC binds the grant to the binary cdhash.
    /// After a rebuild, System Settings can still show SkyTTS.app as enabled while
    /// this preflight returns false for the new cdhash.
    static var isGranted: Bool {
        CGPreflightScreenCaptureAccess()
    }

    /// Asks macOS to show the Screen Recording prompt when the system still allows it.
    /// This does not grant permission; the user must approve it.
    @discardableResult
    static func requestFromSystem() -> Bool {
        CGRequestScreenCaptureAccess()
    }

    static var bundleIdentifier: String {
        Bundle.main.bundleIdentifier ?? "(none)"
    }

    static var bundlePath: String {
        Bundle.main.bundlePath
    }

    static var isBundledApp: Bool {
        Bundle.main.bundleURL.pathExtension == "app" && Bundle.main.bundleIdentifier != nil
    }
}
