//
//  FoundRuns.swift
//  SwiftCloneDetectorKit
//
//  The runs of items that match, and the ones found so far.
//

import SwiftSyntax

/// One occurrence of a matched run, before location conversion. A run spans a list of
/// siblings, so it is bounded by two nodes rather than anchored to one.
struct SequenceRun {
    let position: SequencePosition
    let range: SourceRange
    let startNode: Syntax
    let endNode: Syntax

    /// How many lines it covers, from its first item's start to its last item's end.
    /// Several short statements can share a line, so a minimum number of items does
    /// not imply a line span the way it looks like it should.
    func lineCount(in converters: [SourceLocationConverter]) -> Int {
        lineSpan(
            from: startNode.positionAfterSkippingLeadingTrivia,
            to: endNode.endPositionBeforeTrailingTrivia,
            in: converters[range.fileIndex]
        )
    }
}

/// Runs of `length` items that are copies of each other, in the order they come in.
struct SequenceRunClass {
    let mass: Int
    let length: Int
    let runs: [SequenceRun]

    /// The items its runs take up, if they are side by side in one list: one pattern,
    /// repeated. Nil if they are apart.
    var repetition: Range<Int>? {
        let first = runs[0].position
        let isRepetition = runs.enumerated().allSatisfy { turn, run in
            run.position.listId == first.listId && run.position.index == first.index + turn * length
        }
        return isRepetition ? first.index..<(first.index + runs.count * length) : nil
    }
}

/// The run classes found so far, and which parts of the lists they hold.
struct FoundRuns {
    // A pattern repeated side by side: the items it takes up, how many make one turn, and
    // how many turns there are.
    private struct Repetition {
        let items: Range<Int>
        let length: Int
        let turns: Int

        // Whether the runs of `runClass`, in the same list, are only the turns of this over
        // again, begun a part of a turn later: a, b, a, b, a is a-b twice, and not b-a twice
        // as well. Runs that are further apart, or more than there are turns, are not.
        func isShifted(as runClass: SequenceRunClass) -> Bool {
            guard runClass.length <= length, runClass.runs.count <= turns else {
                return false
            }
            let first = runClass.runs[0].position.index
            return runClass.runs.enumerated().allSatisfy { turn, run in
                let index = run.position.index
                return index == first + turn * length && items.overlaps(index..<(index + runClass.length))
            }
        }
    }

    private(set) var classes: [SequenceRunClass] = []
    // For each list, how far the found runs that hold an item go: the end of the one that
    // ends last, or 0 if none holds the item.
    private var furthestEnds: [Int: [Int]] = [:]
    // The repetitions found in each list.
    private var repetitions: [Int: [Repetition]] = [:]

    /// Add a class, unless it is a repetition that was found already, only shifted.
    mutating func add(_ runClass: SequenceRunClass, lists: [[SequenceItem]]) {
        let length = runClass.length
        let listId = runClass.runs[0].position.listId
        if runClass.runs.allSatisfy({ $0.position.listId == listId }),
           repetitions[listId, default: []].contains(where: { $0.isShifted(as: runClass) }) {
            return
        }
        if let items = runClass.repetition {
            repetitions[listId, default: []].append(
                Repetition(items: items, length: length, turns: runClass.runs.count)
            )
        }
        classes.append(runClass)
        for position in runClass.runs.map(\.position) {
            let end = position.index + length
            var ends = furthestEnds[position.listId] ?? Array(repeating: 0, count: lists[position.listId].count)
            for index in position.index..<end where ends[index] < end {
                ends[index] = end
            }
            furthestEnds[position.listId] = ends
        }
    }

    /// Whether each of the runs of `length` items at `positions` is inside a found
    /// one, so that a class of them would be dropped from the report anyway.
    func hold(_ positions: [SequencePosition], length: Int) -> Bool {
        positions.allSatisfy { position in
            guard let ends = furthestEnds[position.listId] else {
                return false
            }
            return ends[position.index] >= position.index + length
        }
    }
}
