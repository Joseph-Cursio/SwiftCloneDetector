//
//  CloneOrder.swift
//  SwiftCloneDetectorKit
//
//  A total order on clone classes, so a run is reproducible.
//
//  Every pass gathers its classes by iterating `Dictionary.values`, and Swift
//  reseeds dictionary hashing per process — so the order classes arrive in
//  differs between two runs over identical input. Sorting by mass alone doesn't
//  settle it: `sort` is not stable, so equal-mass classes stay arbitrary.
//
//  That is not only cosmetic. Subsumption claims byte ranges in report order, so
//  when two equal-mass classes overlap, whichever is visited first is reported
//  and the other is dropped as a sub-clone. Without a tie-break the *set* of
//  reported clones can shift between runs, not just its order.
//

/// Where a clone class sorts in a report: largest mass first, ties broken by the
/// earliest source position the class covers.
///
/// Two near-miss classes can still share both. A function at the top of a file is a
/// fragment, and so is the statement that holds it, with the same range: its copies
/// can be in one class as functions and in another as statements. Then the class with
/// more copies goes first, as it covers the other. Last comes the size of the earliest
/// fragment, which makes this a total order: fragments of one range are nested, so
/// their sizes differ, and a pass puts each in one class at most.
struct CloneOrder: Comparable {
    /// Size of the class in AST nodes; the primary, descending key.
    let mass: Int
    /// The earliest range any member covers; the ascending tie-break.
    let earliest: SourceRange
    /// How many members the class has, descending.
    let copies: Int
    /// The size of the member at `earliest`, descending.
    let earliestMass: Int

    /// The order of a class covering `ranges`, all of size `mass`. `ranges` is never
    /// empty in practice; an empty class sorts last.
    init(mass: Int, ranges: [SourceRange]) {
        self.mass = mass
        self.earliest = ranges.min()
            ?? SourceRange(fileIndex: .max, startOffset: .max, endOffset: .max)
        self.copies = ranges.count
        self.earliestMass = mass
    }

    /// The order of a class made of `spans`, which goes by the largest of them.
    init(spans: [FragmentSpan]) {
        let first = spans.min { $0.range < $1.range }
        self.mass = spans.map(\.mass).max() ?? 0
        self.earliest = first?.range
            ?? SourceRange(fileIndex: .max, startOffset: .max, endOffset: .max)
        self.copies = spans.count
        self.earliestMass = first?.mass ?? 0
    }

    static func < (lhs: Self, rhs: Self) -> Bool {
        // Mass descends (biggest clone first); the positional tie-break ascends.
        if lhs.mass != rhs.mass {
            return lhs.mass > rhs.mass
        }
        if lhs.earliest != rhs.earliest {
            return lhs.earliest < rhs.earliest
        }
        if lhs.copies != rhs.copies {
            return lhs.copies > rhs.copies
        }
        return lhs.earliestMass > rhs.earliestMass
    }
}
