//
//  SequenceCloneFinder+Matching.swift
//  SwiftCloneDetectorKit
//
//  Which runs match, one item at a time: the same structure, under one renaming
//  that holds from the first item of the run to the last.
//

import SwiftSyntax

extension SequenceCloneFinder {
    // What the next item of two matching runs must have in common for the longer
    // runs to match too.
    private struct Step: Hashable {
        let blindHash: UInt64
        let reuse: [Int]
    }

    /// The items of the statement or member list `list`.
    func items(of list: Syntax, fileIndex: Int) -> [Item] {
        var lastUse: [String: Int] = [:]
        var nameCount = 0
        return list.children(viewMode: .sourceAccurate).map { child in
            let digest = Structure.hash(of: child, normalization: normalization)
            let firstName = nameCount
            var lastUses: [Int?] = []
            for token in child.tokens(viewMode: .sourceAccurate) {
                guard let key = normalization.renamedKey(for: token) else { continue }
                lastUses.append(lastUse.updateValue(nameCount, forKey: key))
                nameCount += 1
            }
            return Item(
                span: FragmentSpan(fileIndex: fileIndex, node: child, mass: digest.mass),
                blindHash: digest.hash,
                isImport: Self.isImportDeclaration(child),
                firstName: firstName,
                lastUses: lastUses
            )
        }
    }

    /// Split runs that match over `length` items into groups that match over the next
    /// one too. A run with no copy left, or at the end of its list, is in no group.
    /// The groups are in the order of their first runs, so that the search goes the same
    /// way every time: which of two shifted repetitions is found first decides which is kept.
    func groups(of positions: [Position], byItemAt length: Int, lists: [[Item]]) -> [[Position]] {
        var groups: [Step: [Position]] = [:]
        for position in positions {
            let items = lists[position.listId]
            let next = position.index + length
            guard next < items.count else { continue }
            let step = Step(
                blindHash: items[next].blindHash,
                reuse: items[next].reuse(since: items[position.index].firstName)
            )
            groups[step, default: []].append(position)
        }
        return groups.values
            .filter { $0.count >= Self.minimumInstances }
            .sorted { ($0[0].listId, $0[0].index) < ($1[0].listId, $1[0].index) }
    }
}
