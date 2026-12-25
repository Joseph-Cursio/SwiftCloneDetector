//
//  SequenceNaming.swift
//  SwiftCloneDetectorKit
//
//  The identifiers in each item, prepared once, as a run and every shorter run
//  inside it are asked for theirs.
//

import SwiftSyntax

/// The identifiers the items of some lists use, and how much each one counts.
struct SequenceNaming {
    // For each item of each list, the numbers of its identifiers. They are numbered in
    // alphabetical order, so that a sum over them is made in one order in every run of
    // the tool: floating-point addition is not associative.
    private let numbers: [[[Int]]]
    // The weight of the identifier with each number.
    private let weights: [Double]

    init(lists: [[SequenceItem]], weights: IdentifierWeights) {
        let names = lists.map { list in
            list.map { item in
                var seen: Set<String> = []
                collectIdentifiers(in: item.span.node, into: &seen)
                return seen
            }
        }
        let all = names.joined().reduce(into: Set<String>()) { $0.formUnion($1) }.sorted()
        let numbering = Dictionary(uniqueKeysWithValues: all.enumerated().map { ($1, $0) })
        self.numbers = names.map { list in list.map { item in item.compactMap { numbering[$0] } } }
        self.weights = all.map(weights.weight)
    }

    /// The numbers of the identifiers in a run, each once, in order.
    func identifiers(at position: SequencePosition, length: Int) -> [Int] {
        let items = numbers[position.listId][position.index..<(position.index + length)]
        var distinct: [Int] = []
        for number in items.joined().sorted() where number != distinct.last {
            distinct.append(number)
        }
        return distinct
    }

    /// What `identifierOverlap(_:_:weights:)` gives for the identifiers of two runs.
    func overlap(_ lhs: [Int], _ rhs: [Int]) -> Double {
        var shared = 0.0
        var all = 0.0
        var left = 0
        var right = 0
        while left < lhs.count || right < rhs.count {
            let next = min(left < lhs.count ? lhs[left] : .max, right < rhs.count ? rhs[right] : .max)
            let inLeft = left < lhs.count && lhs[left] == next
            let inRight = right < rhs.count && rhs[right] == next
            all += weights[next]
            if inLeft, inRight {
                shared += weights[next]
            }
            left += inLeft ? 1 : 0
            right += inRight ? 1 : 0
        }
        return all > 0 ? shared / all : 1
    }
}
