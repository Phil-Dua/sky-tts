import Foundation

enum CaptureStatus: Equatable {
    case idle
    case selectingArea
    case needsArea
    case needsScreenRecordingPermission
    case capturing
    case recognizing
    case speaking
    case stopped
    case error(String)

    var title: String {
        switch self {
        case .idle:
            return "Idle"
        case .selectingArea:
            return "Selecting area"
        case .needsArea:
            return "Select an area to capture"
        case .needsScreenRecordingPermission:
            return "Screen Recording permission needed"
        case .capturing:
            return "Capturing"
        case .recognizing:
            return "Recognizing text"
        case .speaking:
            return "Speaking"
        case .stopped:
            return "Stopped"
        case .error(let message):
            return "Error: \(message)"
        }
    }

    var isActiveCapture: Bool {
        switch self {
        case .capturing, .recognizing, .speaking:
            return true
        default:
            return false
        }
    }
}
