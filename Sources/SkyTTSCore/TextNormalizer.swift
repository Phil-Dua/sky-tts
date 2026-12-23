import Foundation

/// Normalizes OCR output so small layout differences do not look like new responses.
public enum TextNormalizer {
    public static func normalize(_ text: String) -> String {
        let replacedNewlines = text
            .replacingOccurrences(of: "\u{00a0}", with: " ")
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")

        let lines = replacedNewlines
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { line in
                line.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
            }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        return lines.joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Text prepared for speech. Newlines become brief pauses via punctuation.
    public static func speechText(from text: String) -> String {
        let normalized = normalize(text)
        return normalized
    }
}
