//
//  CloneTable.swift
//  SwiftCloneDetectorSpecs
//
//  How a feature writes a clone: in one cell, as the places it is at, and in a
//  table, as the parts of it a baseline looks at.
//

import Gherkin
import SwiftCloneDetectorKit

enum CloneTable {
    /// A row of a table of clones.
    struct Row {
        /// The clone it describes.
        let clone: CloneClass
        /// Its cells in the `columns`, as written.
        let cells: [String]
        /// Its cell in the extra column, or empty in a table without one.
        let extra: String
    }

    /// The columns that describe a clone.
    static let columns = ["instances", "mass", "code", "similarity"]

    private static let separator = ", "

    /// `A.swift:1-7, B.swift:1-7`: each place's file, first line and last line,
    /// in the order of their paths and lines. The order a run finds files in is
    /// the file system's.
    static func instances(of cloneClass: CloneClass) -> String {
        places(cloneClass.instances)
    }

    static func places(_ instances: [CloneInstance]) -> String {
        instances
            .sorted { ($0.path, $0.startLine, $0.startColumn) < ($1.path, $1.startLine, $1.startColumn) }
            .map { "\($0.path):\($0.startLine)-\($0.endLine)" }
            .joined(separator: separator)
    }

    /// The rows under the header of `table`, whose columns have to be `columns`,
    /// then `extraColumn` if one is named. A cell that isn't what its column holds
    /// fails.
    static func rows(of table: DataTable, extraColumn: String? = nil) throws -> [Row] {
        let expected = columns + [extraColumn].compactMap(\.self)
        try expect(
            table.header == expected,
            "The table's columns are \(expected.joined(separator: separator)), in that order, "
                + "not \((table.header ?? []).joined(separator: separator))."
        )
        try expect(table.rows.count > 1, "The table has no clones, only a header.")
        return try table.hashes().map { cells in
            Row(
                clone: try clone(from: cells),
                cells: columns.map { cells[$0] ?? "" },
                extra: extraColumn.flatMap { cells[$0] } ?? ""
            )
        }
    }

    private static func clone(from cells: [String: String]) throws -> CloneClass {
        let mass = cells["mass"] ?? ""
        let similarity = cells["similarity"] ?? ""
        guard let massValue = Int(mass) else {
            throw StepFailure("A mass is a whole number, not \"\(mass)\".")
        }
        let similarityValue = Double(similarity)
        try expect(
            similarity.isEmpty || similarityValue.map { (0...1).contains($0) } == true,
            "A similarity is between 0 and 1, or empty for an exact clone, not \"\(similarity)\"."
        )
        let instances = try (cells["instances"] ?? "").components(separatedBy: separator).map(instance)
        return CloneClass(
            mass: massValue,
            instances: instances,
            codeHashes: try codeHashes(from: cells["code"] ?? "", copies: instances.count),
            similarity: similarityValue,
            pass: similarity.isEmpty ? .subtree : .nearMiss
        )
    }

    /// The code of each copy goes by a name, or by one name for all if it is the same.
    private static func codeHashes(from text: String, copies: Int) throws -> [UInt64] {
        let names = text.isEmpty ? [] : text.components(separatedBy: separator)
        try expect(
            names.count == 1 || names.count == copies,
            "The code is one name, or one for each copy, not \"\(text)\"."
        )
        let hashes = names.map { name in
            name.utf8.reduce(UInt64(0)) { $0 &* 31 &+ UInt64($1) }
        }
        return names.count == copies ? hashes : Array(repeating: hashes[0], count: copies)
    }

    private static func instance(from text: String) throws -> CloneInstance {
        let parts = text.split(separator: ":")
        let lines = parts.last?.split(separator: "-").compactMap { Int($0) } ?? []
        guard parts.count == 2, lines.count == 2 else {
            throw StepFailure("A clone's place is written \"A.swift:1-7\", not \"\(text)\".")
        }
        return CloneInstance(
            path: String(parts[0]),
            startLine: lines[0],
            startColumn: 1,
            endLine: lines[1],
            endColumn: 1
        )
    }
}
