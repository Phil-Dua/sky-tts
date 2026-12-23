import Foundation

public enum TextSimilarity {
    public static func levenshteinDistance(_ lhs: String, _ rhs: String) -> Int {
        let a = Array(lhs)
        let b = Array(rhs)
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }

        var previous = Array(0...b.count)
        var current = Array(repeating: 0, count: b.count + 1)

        for i in 1...a.count {
            current[0] = i
            for j in 1...b.count {
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                current[j] = min(
                    previous[j] + 1,
                    current[j - 1] + 1,
                    previous[j - 1] + cost
                )
            }
            swap(&previous, &current)
        }
        return previous[b.count]
    }

    /// True when two OCR strings are close enough to treat as the same on-screen text.
    public static func isNearDuplicate(
        _ lhs: String,
        _ rhs: String,
        maxDistanceRatio: Double = 0.08,
        maxAbsoluteDistance: Int = 3
    ) -> Bool {
        if lhs == rhs { return true }
        if lhs.isEmpty || rhs.isEmpty { return false }

        let distance = levenshteinDistance(lhs, rhs)
        if distance <= maxAbsoluteDistance && min(lhs.count, rhs.count) >= 12 {
            return true
        }

        let longest = max(lhs.count, rhs.count)
        let ratio = Double(distance) / Double(longest)
        return ratio <= maxDistanceRatio
    }
}
