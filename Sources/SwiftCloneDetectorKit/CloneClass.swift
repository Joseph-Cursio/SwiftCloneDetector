//
//  CloneClass.swift
//  SwiftCloneDetectorKit
//
//  The public result type. A clone class is a set of two-or-more source
//  locations whose AST subtrees are structurally identical under the active
//  normalization.
//

/// A set of two-or-more source locations whose AST subtrees match under the
/// active normalization — one detected clone.
public struct CloneClass: Sendable {
    /// Size of the shared subtree in AST nodes — the significance metric.
    public let mass: Int
    /// The matching source locations, two or more.
    public let instances: [CloneInstance]
    /// For near-miss (Type-3) classes, the minimum pairwise structural
    /// similarity in [0, 1]. `nil` for exact (Type-1/2) classes.
    public let similarity: Double?
    /// Which search found this. Meaningful when passes run together, where a
    /// report otherwise cannot say why one finding is exact and the next is 87%.
    public let pass: DetectionPass
    /// A hash of the code of each copy, in ascending order. What things are named and the
    /// values of numbers and strings don't change it. They are all the same but for a near-miss clone.
    public let codeHashes: [UInt64]
    /// The size to sort by when passes are merged: the mass, or for a near-miss class the
    /// mass of a larger one with only some of these copies, which it is reported instead
    /// of. That one would go before an exact class that is as large as this one, and
    /// could hide it. An exact class keeps its place, as it could hide a near-miss class.
    var mergingMass: Int

    public init(
        mass: Int,
        instances: [CloneInstance],
        codeHashes: [UInt64],
        similarity: Double? = nil,
        pass: DetectionPass = .subtree
    ) {
        self.mass = mass
        self.instances = instances
        self.codeHashes = codeHashes.sorted()
        self.similarity = similarity
        self.pass = pass
        self.mergingMass = mass
    }
}
