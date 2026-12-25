//
//  Structure.swift
//  SwiftCloneDetectorKit
//
//  Shared structural-digest helpers: a blind hash (fast bucketing) and a
//  consistent-renaming signature (match confirmation). Used by the sequence
//  finder to hash and confirm statement runs, and by CloneFinder to confirm
//  exact matches — the same scheme, in one place.
//

import SwiftSyntax

/// Structural digests over a syntax subtree.
enum Structure {
    /// The blind structural hash and node mass of `node`. Leaf tokens fold
    /// through the normalization's canonical (blind) form, so the hash is fast
    /// and order-independent — the right pre-filter for bucketing.
    static func hash(of node: Syntax, normalization: Normalization) -> (hash: UInt64, mass: Int) {
        if let token = node.as(TokenSyntax.self) {
            var hasher = FNV64()
            hasher.combine("T:")
            hasher.combine(normalization.canonicalText(for: token))
            return (hasher.value, 1)
        }

        var hasher = FNV64()
        hasher.combine("N:\(node.kind)")
        var mass = 1
        for child in node.children(viewMode: .sourceAccurate) {
            let result = hash(of: child, normalization: normalization)
            hasher.combine(result.hash)
            mass += result.mass
        }
        return (hasher.value, mass)
    }

    /// Append `node`'s consistent-renaming signature to `parts`. `mapping` is
    /// threaded by the caller, so passing it across several sibling nodes makes
    /// identifier reuse consistent over a whole run, not just one node.
    static func appendSignature(
        of node: Syntax,
        normalization: Normalization,
        into parts: inout [String],
        mapping: inout [String: Int]
    ) {
        if let token = node.as(TokenSyntax.self) {
            parts.append(normalization.consistentText(for: token, mapping: &mapping))
            return
        }
        parts.append("(\(node.kind)")
        for child in node.children(viewMode: .sourceAccurate) {
            appendSignature(of: child, normalization: normalization, into: &parts, mapping: &mapping)
        }
        parts.append(")")
    }

    /// A hash of the code of `nodes`, one copy of a clone, for its fingerprint. It is the
    /// same for all copies that match, whichever clone type is searched for.
    ///
    /// Literals count only as an integer, a decimal or a string (`true` and `false` are
    /// keywords, so they do count), and names only by which of them are the same. So a known
    /// clone isn't new when something in it is renamed or a value changed, but it is when it
    /// uses one variable in place of another.
    static func codeHash(of nodes: some Sequence<Syntax>) -> UInt64 {
        var hash = FNV64()
        var mapping: [String: Int] = [:]
        func walk(_ node: Syntax) {
            if let token = node.as(TokenSyntax.self) {
                if case .identifier = token.tokenKind {
                    hash.combine(Normalization.type2.consistentText(for: token, mapping: &mapping))
                } else {
                    hash.combine(Normalization.type2.canonicalText(for: token))
                }
                hash.combine(" ")
                return
            }
            hash.combine("(\(node.kind) ")
            for child in node.children(viewMode: .sourceAccurate) {
                walk(child)
            }
            hash.combine(")")
        }
        for node in nodes {
            walk(node)
        }
        return hash.value
    }
}
