import Foundation

/// Compares release tags and bundle versions. Tags may carry a leading v,
/// and a missing component counts as zero, so 1.0 equals 1.0.0.
public enum VersionText {
    public static func numbers(_ raw: String) -> [Int] {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("v") || text.hasPrefix("V") {
            text.removeFirst()
        }
        return text.split(separator: ".").map { part in
            Int(part.prefix { $0.isNumber }) ?? 0
        }
    }

    public static func isNewer(_ candidate: String, than current: String) -> Bool {
        let lhs = numbers(candidate)
        let rhs = numbers(current)
        for index in 0 ..< max(lhs.count, rhs.count) {
            let left = index < lhs.count ? lhs[index] : 0
            let right = index < rhs.count ? rhs[index] : 0
            if left != right {
                return left > right
            }
        }
        return false
    }

    public static func same(_ first: String, _ second: String) -> Bool {
        !isNewer(first, than: second) && !isNewer(second, than: first)
    }
}
