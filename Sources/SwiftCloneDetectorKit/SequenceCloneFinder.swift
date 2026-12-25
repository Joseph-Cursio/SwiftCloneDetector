//
//  SequenceCloneFinder.swift
//  SwiftCloneDetectorKit
//
//  Sequence-clone detection: a duplicated *run* of consecutive sibling
//  statements (or members) that isn't a single subtree, so the subtree-anchored
//  CloneFinder misses it. Each statement/member list becomes a sequence of
//  per-item structural hashes. Matching runs are grown one item at a time, for
//  as long as the structure and one renaming hold, and the longest that pass the
//  filters are kept. Each is confirmed with a consistent-renaming signature like
//  CloneFinder's.
//
//  Reported as Type-1/2: a sequence clone is an exact/renamed duplication; only
//  the *shape* it spans (a run, not a subtree) differs.
//

import SwiftSyntax

/// Detects duplicated runs of consecutive sibling statements or members — clones
/// that span a sub-list of a `CodeBlockItemList`/`MemberBlockItemList` rather
/// than a single subtree.
public struct SequenceCloneFinder {
    typealias Item = SequenceItem
    typealias Position = SequencePosition

    // A clone class needs at least this many matching instances.
    static let minimumInstances = 2

    /// Which clone type to catch: `.type1` (exact) or `.type2` (renamed).
    public let normalization: Normalization
    /// Minimum total run size (in AST nodes) to report.
    public let minMass: Int
    /// Minimum number of consecutive items a run must span.
    public let minItems: Int
    /// Minimum distinct identifier tokens a run must carry (0 disables it).
    public let minDistinctIdentifiers: Int
    /// Minimum lines a run must span. `minItems` counts statements, and several
    /// short ones can share a line. 1 disables it.
    public let minLines: Int
    /// Least share of distinct identifiers, in [0, 1], two runs must have in common
    /// to be reported as copies. A list of one repeated shape — enum cases, stored
    /// properties, `static let` constants — matches itself at every offset under
    /// renaming, though each item names something different. 0 disables it. See
    /// `identifierOverlap(_:_:)`.
    public let minIdentifierOverlap: Double

    /// Create a finder. `minMass` floors the total run size; `minItems` is the
    /// smallest run length in statements; `minDistinctIdentifiers` is the
    /// distinct-naming floor (0 = off); `minLines` is the smallest line span
    /// worth reporting (1 = off); `minIdentifierOverlap` is the shared-naming gate
    /// (0 = off).
    public init(
        normalization: Normalization = .type2,
        minMass: Int = 20,
        minItems: Int = 2,
        minDistinctIdentifiers: Int = 0,
        minLines: Int = 2,
        minIdentifierOverlap: Double = 0.25
    ) {
        self.normalization = normalization
        self.minMass = minMass
        self.minItems = minItems
        self.minDistinctIdentifiers = minDistinctIdentifiers
        self.minLines = minLines
        self.minIdentifierOverlap = minIdentifierOverlap
    }

    /// Whether a list item is an `import`, seen through the `CodeBlockItem` or
    /// `MemberBlockItem` wrapper the list holds it in.
    static func isImportDeclaration(_ item: Syntax) -> Bool {
        if let block = item.as(CodeBlockItemSyntax.self) {
            return block.item.is(ImportDeclSyntax.self)
        }
        if let member = item.as(MemberBlockItemSyntax.self) {
            return member.decl.is(ImportDeclSyntax.self)
        }
        return item.is(ImportDeclSyntax.self)
    }

    /// Find all sequence-clone classes across the given sources, largest first
    /// and with runs subsumed by larger runs that contain them.
    public func find(in sources: [SourceInput]) -> [CloneClass] {
        let parsed = parseSources(sources)
        let converters = parsed.map(\.converter)
        var lists: [[Item]] = []
        for source in parsed {
            collectLists(Syntax(source.tree), fileIndex: source.index, into: &lists)
        }

        let weights = minIdentifierOverlap > 0
            ? IdentifierWeights.rarity(over: parsed.map { Syntax($0.tree) })
            : .uniform
        let naming = SequenceNaming(lists: lists, weights: weights)
        let runClasses = detectRuns(in: lists, naming: naming, converters: converters)
        return subsume(runClasses, lists: lists, sources: sources, converters: converters)
    }

    // MARK: - Collect lists

    private func collectLists(_ node: Syntax, fileIndex: Int, into lists: inout [[Item]]) {
        if node.kind == .codeBlockItemList || node.kind == .memberBlockItemList {
            let items = items(of: node, fileIndex: fileIndex)
            if items.count >= minItems {
                lists.append(items)
            }
        }
        for child in node.children(viewMode: .sourceAccurate) {
            collectLists(child, fileIndex: fileIndex, into: &lists)
        }
    }

    // MARK: - Run detection

    private func detectRuns(
        in lists: [[Item]],
        naming: SequenceNaming,
        converters: [SourceLocationConverter]
    ) -> [SequenceRunClass] {
        let starts = lists.indices.flatMap { listId in
            lists[listId].indices.map { Position(listId: listId, index: $0) }
        }
        var found = FoundRuns()
        for group in groups(of: starts, byItemAt: 0, lists: lists) {
            extend(group, length: 1, lists: lists, into: &found) { positions, length in
                emit(positions, length: length, lists: lists, naming: naming).filter { runClass in
                    runClass.runs.allSatisfy { $0.lineCount(in: converters) >= minLines }
                }
            }
        }
        return found.classes
    }

    // Grow a set of positions that already match over `length` items, recursing into
    // each sub-group that matches over one more. Then add what `classes` makes of this
    // group, unless the longer runs found already hold all of it.
    //
    // Longest first, and every length gets its turn, because a longer run can match
    // and still not be reported: it may share too few names, or overlap itself. The
    // copy inside it is then still to be found.
    private func extend(
        _ positions: [Position],
        length: Int,
        lists: [[Item]],
        into found: inout FoundRuns,
        classes: ([Position], Int) -> [SequenceRunClass]
    ) {
        // Runs that all overlap can't be told apart as copies, nor can longer ones.
        guard let first = positions.first, let last = positions.last,
              first.listId != last.listId || last.index - first.index >= length else {
            return
        }
        for group in groups(of: positions, byItemAt: length, lists: lists) {
            extend(group, length: length + 1, lists: lists, into: &found, classes: classes)
        }
        guard length >= minItems, !found.hold(positions, length: length) else {
            return
        }
        for runClass in classes(positions, length) {
            found.add(runClass, lists: lists)
        }
    }

    // Apply the size and identifier floors to a group of matching runs, split it by
    // shared naming, and drop self-overlapping runs. What is left is confirmed with full
    // signatures, as a hash can be the same by chance. That comes last because it costs
    // the most, and most groups don't get that far.
    private func emit(
        _ positions: [Position],
        length: Int,
        lists: [[Item]],
        naming: SequenceNaming
    ) -> [SequenceRunClass] {
        let mass = runMass(positions[0], length, lists: lists)
        guard mass >= minMass, !isAllImports(positions[0], length, lists: lists) else {
            return []
        }
        let identifiers = positions.map { naming.identifiers(at: $0, length: length) }
        guard identifiers[0].count >= minDistinctIdentifiers else {
            return []
        }

        var classes: [SequenceRunClass] = []
        for group in namingGroups(identifiers, naming: naming) {
            let runs = nonOverlappingRuns(group.map { positions[$0] }, length, lists: lists)
            guard runs.count >= Self.minimumInstances else { continue }
            let confirmed = Dictionary(grouping: runs) { runSignature($0.position, length, lists: lists) }
            for copies in confirmed.values where copies.count >= Self.minimumInstances {
                classes.append(SequenceRunClass(mass: mass, length: length, runs: copies))
            }
        }
        return classes
    }

    // MARK: - Run helpers

    private func runMass(_ position: Position, _ length: Int, lists: [[Item]]) -> Int {
        var total = 0
        for offset in 0..<length {
            total += lists[position.listId][position.index + offset].span.mass
        }
        return total
    }

    private func runSignature(_ position: Position, _ length: Int, lists: [[Item]]) -> String {
        var parts: [String] = []
        var mapping: [String: Int] = [:]
        for offset in 0..<length {
            Structure.appendSignature(
                of: lists[position.listId][position.index + offset].span.node,
                normalization: normalization,
                into: &parts,
                mapping: &mapping
            )
        }
        return parts.joined(separator: " ")
    }

    private func nonOverlappingRuns(_ positions: [Position], _ length: Int, lists: [[Item]]) -> [SequenceRun] {
        let sorted = positions
            .map { position -> SequenceRun in
                let start = lists[position.listId][position.index]
                let end = lists[position.listId][position.index + length - 1]
                return SequenceRun(
                    position: position,
                    range: SourceRange(
                        fileIndex: start.span.fileIndex,
                        startOffset: start.span.startOffset,
                        endOffset: end.span.endOffset
                    ),
                    startNode: start.span.node,
                    endNode: end.span.node
                )
            }
            .sorted { $0.range < $1.range }

        var kept: [SequenceRun] = []
        var lastEnd: [Int: Int] = [:]
        for instance in sorted {
            if let end = lastEnd[instance.range.fileIndex], instance.range.startOffset < end { continue }
            kept.append(instance)
            lastEnd[instance.range.fileIndex] = instance.range.endOffset
        }
        return kept
    }

    // MARK: - Subsumption

    private func subsume(
        _ runClasses: [SequenceRunClass],
        lists: [[Item]],
        sources: [SourceInput],
        converters: [SourceLocationConverter]
    ) -> [CloneClass] {
        // Largest runs first, ties broken by position so the run is reproducible.
        let ordered = runClasses
            .map { runClass -> (order: CloneOrder, runClass: SequenceRunClass) in
                (CloneOrder(mass: runClass.mass, ranges: runClass.runs.map(\.range)), runClass)
            }
            .sorted { $0.order < $1.order }
            .map(\.runClass)
        var claimed = ClaimedRanges()
        var result: [CloneClass] = []

        for runClass in ordered {
            if runClass.runs.allSatisfy({ claimed.covers($0.range) }) { continue }
            for instance in runClass.runs {
                claimed.claim(instance.range)
            }

            let instances = runClass.runs.map { instance -> CloneInstance in
                let converter = converters[instance.range.fileIndex]
                let start = converter.location(for: instance.startNode.positionAfterSkippingLeadingTrivia)
                let end = converter.location(for: instance.endNode.endPositionBeforeTrailingTrivia)
                return CloneInstance(
                    path: sources[instance.range.fileIndex].path,
                    startLine: start.line,
                    startColumn: start.column,
                    endLine: end.line,
                    endColumn: end.column
                )
            }
            let codeHashes = runClass.runs.map(\.position).map { position in
                let items = lists[position.listId][position.index..<(position.index + runClass.length)]
                return Structure.codeHash(of: items.map(\.span.node))
            }
            result.append(CloneClass(
                mass: runClass.mass,
                instances: instances,
                codeHashes: codeHashes,
                pass: .sequence
            ))
        }
        return result
    }
}
