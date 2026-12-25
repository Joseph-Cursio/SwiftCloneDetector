//
//  NearMissFinder.swift
//  SwiftCloneDetectorKit
//
//  Type-3 (near-miss) detection: copies with a few inserted, removed, or changed
//  statements. Each significant subtree is reduced to a characteristic vector of
//  node-kind counts; subtrees whose vectors are similar enough (Sørensen–Dice ≥
//  threshold) are clustered into near-miss clone classes.
//
//  Exact copies are deliberately excluded — a pair with identical structural
//  signatures is a Type-1/2 clone and belongs to `CloneFinder`. This pass reports
//  only the *near*, not the identical.
//

import SwiftSyntax

/// The Type-3 near-miss clone detector: copies that drifted by a few inserted,
/// removed, or changed statements, clustered by characteristic-vector similarity.
public struct NearMissFinder {
    // A significant subtree recorded during the walk: where it is, plus the
    // characteristic vector it is clustered by, the signature that excludes
    // exact copies, and the names the identifier-overlap gate compares.
    struct Fragment {
        let span: FragmentSpan
        let vector: CharacteristicVector
        let signature: String
        /// Distinct identifiers in the fragment; empty when the gate is off.
        let identifiers: Set<String>
    }

    // A near-miss cluster needs at least this many members.
    static let minimumClusterSize = 2
    // Sørensen–Dice's overlap factor, reused in the size-prune ratio t / (2 - t).
    static let diceOverlapFactor = 2.0

    /// Minimum subtree size (in AST nodes) to consider.
    public let minMass: Int
    /// Sørensen–Dice similarity threshold in [0, 1] for two subtrees to be
    /// considered near-miss clones.
    public let similarityThreshold: Double
    /// Minimum count of distinct identifier tokens a fragment must carry to be
    /// considered. Drops large-but-repetitive structure with little unique
    /// naming. 0 disables it.
    public let minDistinctIdentifiers: Int
    /// Minimum lines a fragment must span. `minMass` counts AST nodes, and twenty
    /// of them fit on one line, so a mass floor alone reports single-line
    /// fragments nobody can act on. 1 disables it.
    public let minLines: Int
    /// Weight node kinds by how rare they are across this run's fragments, so a
    /// kind every fragment carries stops deciding whether two are copies.
    public let useRarityWeighting: Bool
    /// Least mean node-kind weight a fragment may carry and still be compared.
    /// 0 disables it. See ``FragmentScoring/distinctiveness(_:)``.
    public let minDistinctiveness: Double
    /// Least share of distinct identifiers, in [0, 1], two fragments must have in
    /// common to be near copies of each other. The node-kind vector is blind to
    /// names, so without it two unrelated models built from the same constructs
    /// cluster. 0 disables it. See `identifierOverlap(_:_:)`.
    public let minIdentifierOverlap: Double

    // Type-3 distinguishes structure, not token text, so signatures normalize
    // identifiers/literals away — the same basis the Type-2 pass uses.
    private let normalization = Normalization.type2

    /// Create a finder. `minMass` is the smallest subtree (in AST nodes) worth
    /// reporting; `similarityThreshold` is the Sørensen–Dice cutoff in [0, 1];
    /// `minDistinctIdentifiers` is the distinct-naming floor (0 = off);
    /// `minIdentifierOverlap` is the shared-naming gate (0 = off).
    public init(
        minMass: Int = 30,
        similarityThreshold: Double = 0.85,
        minDistinctIdentifiers: Int = 0,
        minLines: Int = 2,
        useRarityWeighting: Bool = true,
        minDistinctiveness: Double = 1.55,
        minIdentifierOverlap: Double = 0.25
    ) {
        self.minMass = minMass
        self.similarityThreshold = similarityThreshold
        self.minDistinctIdentifiers = minDistinctIdentifiers
        self.minLines = minLines
        self.useRarityWeighting = useRarityWeighting
        self.minDistinctiveness = minDistinctiveness
        self.minIdentifierOverlap = minIdentifierOverlap
    }

    /// Find all Type-3 near-miss clone classes across the given sources, largest
    /// first and with nested sub-clones subsumed.
    public func find(in sources: [SourceInput]) -> [CloneClass] {
        let parsed = parseSources(sources)
        let converters = parsed.map(\.converter)
        var fragments: [Fragment] = []
        for source in parsed {
            collect(
                Syntax(source.tree),
                fileIndex: source.index,
                converter: source.converter,
                into: &fragments
            )
        }

        let scoring = FragmentScoring(
            vectors: fragments.map(\.vector),
            useRarityWeighting: useRarityWeighting
        )
        let naming = minIdentifierOverlap > 0
            ? IdentifierWeights.rarity(over: parsed.map { Syntax($0.tree) })
            : .uniform
        let clusters = cluster(fragments, scoring: scoring, naming: naming)
        return report(
            clusters,
            fragments: fragments,
            sources: sources,
            converters: converters,
            scoring: scoring
        )
    }

    // MARK: - Walk + vector

    private func collect(
        _ root: Syntax,
        fileIndex: Int,
        converter: SourceLocationConverter,
        into fragments: inout [Fragment]
    ) {
        // Tokens count toward `mass` (size) but not the vector, which stays a
        // purely structural fingerprint of composite node kinds.
        @discardableResult
        func walk(_ node: Syntax) -> (vector: CharacteristicVector, mass: Int) {
            if node.is(TokenSyntax.self) {
                return (CharacteristicVector(), 1)
            }

            var vector = CharacteristicVector()
            vector.add(node.kind)
            var mass = 1
            for child in node.children(viewMode: .sourceAccurate) {
                let result = walk(child)
                vector.merge(result.vector)
                mass += result.mass
            }

            if mass >= minMass, AnchorKinds.all.contains(node.kind),
               minDistinctIdentifiers == 0 || distinctIdentifierCount(in: node) >= minDistinctIdentifiers,
               lineSpan(of: node, in: converter) >= minLines {
                var identifiers: Set<String> = []
                if minIdentifierOverlap > 0 {
                    collectIdentifiers(in: node, into: &identifiers)
                }
                fragments.append(Fragment(
                    span: FragmentSpan(fileIndex: fileIndex, node: node, mass: mass),
                    vector: vector,
                    signature: signature(of: node),
                    identifiers: identifiers
                ))
            }
            return (vector, mass)
        }
        walk(root)
    }

    private func signature(of node: Syntax) -> String {
        var parts: [String] = []
        func emit(_ node: Syntax) {
            if let token = node.as(TokenSyntax.self) {
                parts.append(normalization.canonicalText(for: token))
                return
            }
            parts.append("(\(node.kind)")
            for child in node.children(viewMode: .sourceAccurate) {
                emit(child)
            }
            parts.append(")")
        }
        emit(node)
        return parts.joined(separator: " ")
    }

    // MARK: - Report + subsumption

    private func report(
        _ clusters: [[Int]],
        fragments: [Fragment],
        sources: [SourceInput],
        converters: [SourceLocationConverter],
        scoring: FragmentScoring
    ) -> [CloneClass] {
        // Largest clones first, so nested sub-clones get subsumed. A near-miss
        // cluster's members differ in size, so the largest one sets its mass.
        let ordered = clusters
            .map { cluster -> (order: CloneOrder, cluster: [Int]) in
                let spans = cluster.map { fragments[$0].span }
                return (CloneOrder(mass: spans.map(\.mass).max() ?? 0, spans: spans), cluster)
            }
            .sorted { $0.order < $1.order }
            .map(\.cluster)

        var claimed = ClaimedRanges()
        var result: [CloneClass] = []

        for cluster in ordered {
            let memberIndices = withoutSelfOverlap(cluster, fragments: fragments)
            let members = memberIndices.map { fragments[$0] }
            guard members.count >= Self.minimumClusterSize else { continue }
            if members.allSatisfy({ claimed.covers($0.span) }) { continue }

            for member in members {
                claimed.claim(member.span)
            }

            let instances = members.map { member in
                member.span.cloneInstance(
                    path: sources[member.span.fileIndex].path,
                    converter: converters[member.span.fileIndex]
                )
            }

            result.append(CloneClass(
                mass: members.map(\.span.mass).max() ?? 0,
                instances: instances,
                codeHashes: members.map { Structure.codeHash(of: [$0.span.node]) },
                similarity: minimumPairwiseSimilarity(memberIndices, scoring: scoring),
                pass: .nearMiss
            ))
        }
        return result
    }

    /// Members that are not contained inside another member of the *same* cluster.
    ///
    /// The subsumption above is cross-cluster: it drops a cluster whose members all sit inside
    /// ranges a larger clone already claimed. It says nothing about two members of one cluster
    /// overlapping each other, and they can — a fragment and its own parent land together when
    /// the parent adds only a wrapper that near-miss similarity tolerates:
    ///
    /// ```
    /// Clone #2 — 2 instances, 97% similar:
    ///   MLXBackend.swift:304-334
    ///   MLXBackend.swift:303-335
    /// ```
    ///
    /// The difference is `while !buffer.isEmpty {` and its closing brace. That is one region
    /// matched against itself at two granularities, not a copy of anything, and it is worse than
    /// noise: it inflates the duplicated-line total (which counts every instance) to the point of
    /// meaninglessness — 63,141 lines reported against a 66,469-line project, 95% duplication.
    ///
    /// Keeps the largest, which is the reading a caller wants: the outer fragment is where the
    /// duplication would have to be resolved if it were real.
    ///
    /// Containment is *strict*, so two members with identical ranges in one file do not remove
    /// each other and leave the cluster empty.
    private func withoutSelfOverlap(_ members: [Int], fragments: [Fragment]) -> [Int] {
        members.filter { index in
            let candidate = fragments[index]
            return !members.contains { otherIndex in
                candidate.span.range.isStrictlyContained(in: fragments[otherIndex].span.range)
            }
        }
    }

    private func minimumPairwiseSimilarity(_ members: [Int], scoring: FragmentScoring) -> Double {
        var minimum = 1.0
        for outer in 0..<members.count {
            for inner in (outer + 1)..<members.count {
                minimum = min(minimum, scoring.similarity(members[outer], members[inner]))
            }
        }
        return minimum
    }
}
