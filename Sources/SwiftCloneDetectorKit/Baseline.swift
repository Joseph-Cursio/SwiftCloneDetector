//
//  Baseline.swift
//  SwiftCloneDetectorKit
//
//  The on-disk baseline: the set of clones a codebase has already accepted, so
//  a CI gate can fail only on clones that are new since it was recorded.
//

/// The on-disk baseline: the set of clones a codebase has already accepted.
public struct Baseline: Codable, Sendable, Equatable {
    /// Bumped if the fingerprint scheme ever changes, so a stale baseline is
    /// detectable rather than silently mismatching every clone. Version 1 left out
    /// the code, so a clone could be taken for another of its size. Version 2 had a
    /// near-miss clone's similarity, which files that have nothing to do with it change.
    public static let currentVersion = 3

    public let version: Int
    public let clones: [BaselineEntry]

    public init(clones: [BaselineEntry], version: Int = Self.currentVersion) {
        self.version = version
        self.clones = clones
    }

    /// Build a baseline from detected clones, sorted by fingerprint for stable,
    /// review-friendly diffs.
    public init(classes: [CloneClass]) {
        self.version = Self.currentVersion
        self.clones = classes
            .map(BaselineEntry.init(cloneClass:))
            .sorted { $0.fingerprint < $1.fingerprint }
    }

    /// Split freshly detected clones into those already recorded here and those that
    /// are new — the only ones a baseline-gated run should fail on.
    ///
    /// Clones can share a fingerprint. If there are more with one than were recorded,
    /// at least one is new, and as nothing says which, all of them are reported.
    public func partition(_ classes: [CloneClass]) -> (new: [CloneClass], known: [CloneClass]) {
        partition(classes) { $0 }
    }

    /// The same for values that each hold a clone, such as a `CrossProjectClone`.
    public func partition<Clone>(
        _ clones: [Clone],
        cloneClass: (Clone) -> CloneClass
    ) -> (new: [Clone], known: [Clone]) {
        let recorded = Dictionary(grouping: self.clones, by: \.fingerprint).mapValues(\.count)
        let fingerprints = clones.map { cloneFingerprint(for: cloneClass($0)) }
        let found = Dictionary(grouping: fingerprints) { $0 }.mapValues(\.count)

        var new: [Clone] = []
        var known: [Clone] = []
        for (clone, fingerprint) in zip(clones, fingerprints) {
            if found[fingerprint, default: 0] <= recorded[fingerprint, default: 0] {
                known.append(clone)
            } else {
                new.append(clone)
            }
        }
        return (new, known)
    }
}
