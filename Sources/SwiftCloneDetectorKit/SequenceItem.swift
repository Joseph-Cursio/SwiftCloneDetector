//
//  SequenceItem.swift
//  SwiftCloneDetectorKit
//
//  What the sequence pass compares: the items of a statement or member list.
//

import SwiftSyntax

/// Where a run starts: a list, and the index of an item in it.
struct SequencePosition {
    let listId: Int
    let index: Int
}

/// One element of a statement or member list: where it is, and what it is matched by
/// against an element of another list.
struct SequenceItem {
    let span: FragmentSpan
    /// The hash of its structure, blind to the names a copy may change.
    let blindHash: UInt64
    /// Whether this item is an `import` declaration. A run of them matches every
    /// other file's imports and is never duplication anyone removes.
    let isImport: Bool
    /// The place in the whole list of its first name that a copy may change.
    let firstName: Int
    /// For each such name in the item, the place in the list where the same one was
    /// last used, or nil if it is new there.
    let lastUses: [Int?]

    /// How the item's names repeat ones used since `start`, the first name of a run:
    /// for each, how many names back it was last used, or 0 if it is new to the run.
    ///
    /// Two runs of one structure are renamed copies of each other exactly when all of
    /// this is the same in both. Unlike a renaming, it can be checked item by item.
    func reuse(since start: Int) -> [Int] {
        lastUses.enumerated().map { offset, lastUse in
            guard let lastUse, lastUse >= start else {
                return 0
            }
            return firstName + offset - lastUse
        }
    }
}
