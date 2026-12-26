//
//  ClaimedRanges.swift
//  SwiftCloneDetectorKit
//
//  Sub-clone subsumption, shared by every pass. Each detector reports its clone
//  classes largest first and claims the byte ranges it just reported; a later,
//  smaller class whose every instance already sits inside a claimed range is a
//  sub-clone of something the caller has been told about, so it is dropped. In
//  the exact and near-miss passes, and where passes are merged, a class that has only
//  some of the copies another lists is dropped before that.
//

/// Byte ranges already covered by a reported clone, bucketed by file.
///
/// Passes differ in what they match on but agree on this bookkeeping, so it
/// lives here rather than being restated in each `subsume` step.
struct ClaimedRanges {
    private var byFile: [Int: [SourceRange]] = [:]

    /// Whether `range` lies wholly inside a range that has already been claimed.
    func covers(_ range: SourceRange) -> Bool {
        guard let ranges = byFile[range.fileIndex] else {
            return false
        }
        return ranges.contains { range.isContained(in: $0) }
    }

    /// Record `range` as reported, so anything nested inside it is treated as a
    /// sub-clone from here on.
    mutating func claim(_ range: SourceRange) {
        byFile[range.fileIndex, default: []].append(range)
    }

    /// Whether `span` lies wholly inside an already-claimed range.
    func covers(_ span: FragmentSpan) -> Bool {
        covers(span.range)
    }

    /// Record `span`'s byte range as reported.
    mutating func claim(_ span: FragmentSpan) {
        claim(span.range)
    }

    /// `classes` without each one whose every range is also in another that has more and
    /// `canReplace` it, and for each the mass of the largest it is reported instead of,
    /// or its own.
    ///
    /// The same code can be in two classes. At the top level of a file, a function and
    /// the statement that holds it have one range, and in a type a member holds it
    /// instead. So the copies outside types match as statements, and with those in types
    /// only as functions. The statements are larger by a node, and would be reported
    /// first, and then the functions, for the copies still missing.
    static func withoutPartial<Class, Range: Hashable>(
        _ classes: [Class],
        ranges: (Class) -> [Range],
        mass: (Class) -> Int,
        canReplace: (_ whole: Class, _ partial: Class) -> Bool = { _, _ in true }
    ) -> [(largestMass: Int, cloneClass: Class)] {
        let rangeSets = classes.map { Set(ranges($0)) }
        var holders: [Range: [Int]] = [:]
        for (index, rangeSet) in rangeSets.enumerated() {
            for range in rangeSet {
                holders[range, default: []].append(index)
            }
        }
        var largestMasses = classes.map(mass)
        var isPartial = Array(repeating: false, count: classes.count)
        for (index, rangeSet) in rangeSets.enumerated() {
            let holdersOfOne = rangeSet.first.flatMap { holders[$0] } ?? []
            for holder in holdersOfOne
            where rangeSet.isStrictSubset(of: rangeSets[holder]) && canReplace(classes[holder], classes[index]) {
                isPartial[index] = true
                largestMasses[holder] = max(largestMasses[holder], mass(classes[index]))
            }
        }
        return classes.indices
            .filter { !isPartial[$0] }
            .map { (largestMasses[$0], classes[$0]) }
    }
}
