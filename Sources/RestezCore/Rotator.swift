import Foundation

/// Walks a pool in shuffled rounds, so nothing repeats until everything
/// has been seen once, and the same line never appears twice in a row.
public struct Rotator {
    private let items: [String]
    private var bag: [Int] = []
    private var last: Int?

    public init(_ items: [String]) {
        precondition(!items.isEmpty, "Rotator needs at least one line")
        self.items = items
    }

    public mutating func next() -> String {
        if bag.isEmpty {
            bag = Array(items.indices).shuffled()
            if items.count > 1, let last, bag.last == last {
                bag.swapAt(0, bag.count - 1)
            }
        }
        let index = bag.removeLast()
        last = index
        return items[index]
    }
}
