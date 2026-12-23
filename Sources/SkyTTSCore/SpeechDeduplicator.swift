import Foundation

public enum DedupAction: Equatable, Sendable {
    case none
    case speak(String)
    case cleared
}

/// Turns a stream of OCR snapshots into speak-once decisions.
///
/// Rules:
/// - Wait until the same normalized text is seen for `stabilityCount` frames.
/// - Speak a stable string only when it is new.
/// - After speaking, ignore near-duplicate OCR jitter of that same response.
/// - If the new string extends the last spoken string, speak only the suffix.
/// - After the region stays empty, reset so a later identical response can be spoken.
public struct SpeechDeduplicator: Sendable {
    public var stabilityCount: Int
    public var emptyStabilityCount: Int
    public var minimumLength: Int
    public var nearDuplicateRatio: Double

    public private(set) var lastSpokenNormalized: String?
    public private(set) var candidateNormalized: String?
    public private(set) var candidateCount: Int
    public private(set) var emptyCount: Int

    public init(
        stabilityCount: Int = 2,
        emptyStabilityCount: Int = 3,
        minimumLength: Int = 2,
        nearDuplicateRatio: Double = 0.08
    ) {
        self.stabilityCount = max(1, stabilityCount)
        self.emptyStabilityCount = max(1, emptyStabilityCount)
        self.minimumLength = max(1, minimumLength)
        self.nearDuplicateRatio = nearDuplicateRatio
        self.lastSpokenNormalized = nil
        self.candidateNormalized = nil
        self.candidateCount = 0
        self.emptyCount = 0
    }

    public mutating func reset() {
        lastSpokenNormalized = nil
        candidateNormalized = nil
        candidateCount = 0
        emptyCount = 0
    }

    public mutating func ingest(_ rawText: String) -> DedupAction {
        let normalized = TextNormalizer.normalize(rawText)

        if normalized.count < minimumLength {
            return ingestEmpty()
        }

        emptyCount = 0

        // Stability requires an exact normalized match so flicker cannot become "stable".
        if candidateNormalized == normalized {
            candidateCount += 1
        } else {
            candidateNormalized = normalized
            candidateCount = 1
        }

        guard candidateCount >= stabilityCount, let stable = candidateNormalized else {
            return .none
        }

        return decideSpeak(stable)
    }

    private mutating func ingestEmpty() -> DedupAction {
        candidateNormalized = nil
        candidateCount = 0
        emptyCount += 1

        if emptyCount >= emptyStabilityCount, lastSpokenNormalized != nil {
            lastSpokenNormalized = nil
            return .cleared
        }
        return .none
    }

    private mutating func decideSpeak(_ stable: String) -> DedupAction {
        if let last = lastSpokenNormalized {
            if isSameUtterance(last, stable) {
                lastSpokenNormalized = stable.count >= last.count ? stable : last
                return .none
            }

            if let suffix = extensionSuffix(previous: last, current: stable) {
                lastSpokenNormalized = stable
                if suffix.count < minimumLength {
                    return .none
                }
                return .speak(suffix)
            }
        }

        lastSpokenNormalized = stable
        return .speak(stable)
    }

    private func isSameUtterance(_ lhs: String, _ rhs: String) -> Bool {
        TextSimilarity.isNearDuplicate(lhs, rhs, maxDistanceRatio: nearDuplicateRatio)
    }

    /// If `current` continues `previous`, return only the unspoken remainder.
    private func extensionSuffix(previous: String, current: String) -> String? {
        if current.hasPrefix(previous) {
            return String(current.dropFirst(previous.count))
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }

        guard current.count > previous.count else { return nil }

        let prefix = String(current.prefix(previous.count))
        if isSameUtterance(prefix, previous) {
            return String(current.dropFirst(previous.count))
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return nil
    }
}
