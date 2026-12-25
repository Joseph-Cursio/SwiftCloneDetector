//
//  FragmentNesting.swift
//  SwiftCloneDetectorKit
//
//  Which fragments lie inside a piece of code.
//

/// Fragments in the order of their positions, to find those inside a range without
/// going through all of them.
struct FragmentNesting {
    private let entries: [(index: Int, range: SourceRange)]

    init(of fragments: [(index: Int, range: SourceRange)]) {
        entries = fragments.sorted { $0.range < $1.range }
    }

    /// The indices of the fragments inside `range`, but for one that fills it.
    func fragments(inside range: SourceRange) -> [Int] {
        entries[firstEntry(from: range)...]
            .prefix { $0.range.overlaps(range) }
            .filter { $0.range.isStrictlyContained(in: range) }
            .map(\.index)
    }

    /// The position of the first entry that starts where `range` does or later.
    private func firstEntry(from range: SourceRange) -> Int {
        var low = 0
        var high = entries.count
        while low < high {
            let middle = (low + high) / 2
            let entry = entries[middle].range
            if (entry.fileIndex, entry.startOffset) < (range.fileIndex, range.startOffset) {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low
    }
}
