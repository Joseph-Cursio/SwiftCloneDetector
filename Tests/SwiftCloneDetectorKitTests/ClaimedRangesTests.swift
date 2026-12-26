//
//  ClaimedRangesTests.swift
//  SwiftCloneDetectorKitTests
//
//  Which clone classes are dropped because another has all of their copies and more.
//

@testable import SwiftCloneDetectorKit
import Testing

@Suite("Claimed ranges")
struct ClaimedRangesTests {
    // SwiftSyntax has a `SourceRange` too.
    private func range(_ file: Int, _ start: Int, _ end: Int) -> SwiftCloneDetectorKit.SourceRange {
        SwiftCloneDetectorKit.SourceRange(fileIndex: file, startOffset: start, endOffset: end)
    }

    /// The places in `classes` of those that are kept.
    private func kept(_ classes: [[SwiftCloneDetectorKit.SourceRange]]) -> [Int] {
        ClaimedRanges
            .withoutPartial(Array(classes.enumerated()), ranges: { $0.element }, mass: { _ in 1 })
            .map(\.cloneClass.offset)
    }

    @Test("a class with some of another's ranges is dropped, wherever it is")
    func someOfAnother() {
        let all = [range(0, 0, 9), range(1, 0, 9), range(2, 5, 14)]
        #expect(kept([Array(all.prefix(2)), all]) == [1])
        #expect(kept([all, Array(all.suffix(2))]) == [0])
        #expect(kept([Array(all.prefix(2)), all, all + [range(3, 0, 9)]]) == [2])
    }

    @Test("a class with a range of its own is kept")
    func rangeOfItsOwn() {
        let first = [range(0, 0, 9), range(1, 0, 9)]
        #expect(kept([first, [range(0, 0, 9), range(2, 0, 9), range(3, 0, 9)]]) == [0, 1])
    }

    @Test("a range inside another, or in another file, isn't the same range")
    func similarRanges() {
        let first = [range(0, 0, 9), range(1, 0, 9)]
        #expect(kept([first, [range(0, 0, 9), range(1, 1, 9), range(2, 0, 9)]]) == [0, 1])
        #expect(kept([first, [range(0, 0, 9), range(1, 0, 8), range(2, 0, 9)]]) == [0, 1])
        #expect(kept([first, [range(0, 0, 9), range(3, 0, 9), range(2, 0, 9)]]) == [0, 1])
    }

    @Test("a class that is kept comes with the mass of the largest it stands for, or its own")
    func largestMass() {
        let ranges = (0..<4).map { range($0, 0, 9) }
        let classes = [
            (ranges, 10),
            (Array(ranges.prefix(2)), 12),
            (Array(ranges.suffix(3)), 11),
            ([range(4, 0, 9)], 7),
        ]
        let kept = ClaimedRanges.withoutPartial(classes, ranges: { $0.0 }, mass: { $0.1 })
        #expect(kept.map(\.largestMass) == [12, 7])
        #expect(kept.map(\.cloneClass.1) == [10, 7])
    }

    @Test("only a class that can replace it does so")
    func canReplace() {
        let ranges = (0..<3).map { range($0, 0, 9) }
        let kept = ClaimedRanges.withoutPartial(
            [(ranges, 5), (Array(ranges.prefix(2)), 4), (Array(ranges.suffix(2)), 6)],
            ranges: { $0.0 },
            mass: { $0.1 },
            canReplace: { $0.1 > $1.1 }
        )
        #expect(kept.map(\.cloneClass.1) == [5, 6])
        #expect(kept.map(\.largestMass) == [5, 6])
    }

    @Test("classes with the same ranges are both kept, as neither has more")
    func sameRanges() {
        let ranges = [range(0, 0, 9), range(1, 0, 9)]
        #expect(kept([ranges, ranges]) == [0, 1])
        #expect(kept([]).isEmpty)
    }
}
