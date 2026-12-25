//
//  ParsedSource.swift
//  SwiftCloneDetectorKit
//
//  Concurrent parsing. Parsing each file with SwiftSyntax is the expensive,
//  embarrassingly parallel pass and is independent of the cross-file analysis,
//  so it runs across all cores before the serial matching stage. The collect and
//  match stages stay serial, so results are unchanged.
//
//  This is also where the files are put in order. Which of two overlapping
//  clones of one size is reported, and which copies a clone is made of, goes by
//  where the files come among the others. That must not depend on the order the
//  caller has them in, as a file system lists a folder in any order.
//

import Dispatch
import SwiftParser
import SwiftSyntax

/// A parsed file: its index among the others, its path, its syntax tree, and a
/// location converter built from that tree.
///
/// `@unchecked Sendable` is sound here: a parsed SwiftSyntax tree is immutable,
/// each file is parsed independently into its own arena, and the concurrent
/// parse completes (a barrier) before any tree is read on the calling thread —
/// so no tree is ever mutated or read across threads at the same time.
struct ParsedSource: @unchecked Sendable {
    let index: Int
    let path: String
    let tree: SourceFileSyntax
    let converter: SourceLocationConverter
}

/// Parse every source concurrently, returning the results in the order of their paths,
/// whichever order `sources` is in.
func parseSources(_ sources: [SourceInput]) -> [ParsedSource] {
    let ordered = sources.sorted(by: SourceInput.areInPathOrder)
    let count = ordered.count
    guard count > 0 else {
        return []
    }

    // Each iteration writes a distinct index, so concurrent writes never race;
    // `nonisolated(unsafe)` lets the concurrent closure capture the pointer.
    nonisolated(unsafe) let storage = UnsafeMutablePointer<ParsedSource?>.allocate(capacity: count)
    storage.initialize(repeating: nil, count: count)
    defer {
        storage.deinitialize(count: count)
        storage.deallocate()
    }

    DispatchQueue.concurrentPerform(iterations: count) { index in
        let source = ordered[index]
        let tree = Parser.parse(source: source.text)
        let converter = SourceLocationConverter(fileName: source.path, tree: tree)
        // Each iteration writes a distinct index, so the writes never race.
        storage[index] = ParsedSource(index: index, path: source.path, tree: tree, converter: converter)
    }

    return (0..<count).compactMap { storage[$0] }
}
