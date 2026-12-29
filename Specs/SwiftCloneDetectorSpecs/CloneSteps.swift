//
//  CloneSteps.swift
//  SwiftCloneDetectorSpecs
//
//  The steps the features in Specs/Features use, exactly those Specs/STEPS.md
//  lists. A new phrase goes in both.
//

import Gherkin
@testable import swift_clone_detector
import SwiftCloneDetectorKit

enum CloneSteps {
    typealias Registry = StepRegistry<CloneWorld>

    /// What a file holds where a scenario is only about its path.
    private static let placeholder = "struct Placeholder {}\n"

    static func registry() throws -> Registry {
        var registry = Registry()
        try defineFiles(in: &registry)
        try defineScans(in: &registry)
        try defineFileChecks(in: &registry)
        try defineCloneChecks(in: &registry)
        try defineReportChecks(in: &registry)
        try defineBaselines(in: &registry)
        try defineTerminal(in: &registry)
        return registry
    }

    // MARK: Given

    private static func defineFiles(in registry: inout Registry) throws {
        try registry.define("the Swift file:") { world, context in
            try world.give(file: context.docString().content)
        }
        try registry.define("the Swift file, with CRLF line endings:") { world, context in
            try world.give(file: context.docString().content.replacingOccurrences(of: "\n", with: "\r\n"))
        }
        try registry.define("a Swift file with {string} on line {int} of its header comment") { world, context in
            let marker = context.arguments[0].text
            let line = try int(context.arguments[1])
            try expect(line > 0, "The first line is line 1.")
            let header = Array(repeating: "//", count: line - 1) + ["// \(marker)"]
            try world.give(file: (header + ["struct Model {}"]).joined(separator: "\n"))
        }
        try registry.define("the Swift file {string}:") { world, context in
            try world.write(context.docString().content, to: context.arguments[0].text)
        }
        try registry.define("the Swift file {string}, saved as Latin-1:") { world, context in
            try world.writeLatin1(context.docString().content, to: context.arguments[0].text)
        }
        try registry.define("the Swift files:") { world, context in
            for path in try context.dataTable().singleColumn() {
                try world.write(placeholder, to: path)
            }
        }
        try registry.define("{string} is changed to:") { world, context in
            try world.change(context.arguments[0].text, to: context.docString().content)
        }
        try registry.define("{string} is renamed to {string}") { world, context in
            try world.rename(context.arguments[0].text, to: context.arguments[1].text)
        }
    }

    // MARK: When

    private static func defineScans(in registry: inout Registry) throws {
        try registry.define("the project is scanned") { world, _ in
            try world.scan()
        }
        try registry.define("the project is scanned with the options {string}") { world, context in
            try world.scan(options: options(context.arguments[0]))
        }
        try registry.define("the path {string} is scanned") { world, context in
            try world.scan(context.arguments[0].text)
        }
        try registry.define("the command {string} is run") { world, context in
            try world.run(context.arguments[0].text)
        }
        try registry.define("the project is scanned against the baseline") { world, _ in
            try world.scan(againstBaseline: true)
        }
        try registry.define("the project is scanned against the baseline with the options {string}") { world, context in
            try world.scan(options: options(context.arguments[0]), againstBaseline: true)
        }
    }

    // MARK: Then

    private static func defineFileChecks(in registry: inout Registry) throws {
        try registry.define("the file is generated: {word}") { world, context in
            let expected = try yesOrNo(context.arguments[0].text)
            try expectEqual(
                word(for: GeneratedSource.isGenerated(world.requireFile())),
                word(for: expected),
                what: "Whether the file is generated"
            )
        }
        try registry.define("the glob {string} excludes {string}: {word}") { _, context in
            let expected = try yesOrNo(context.arguments[2].text)
            try expectEqual(
                word(for: isExcluded(context.arguments[1].text, patterns: [context.arguments[0].text])),
                word(for: expected),
                what: "Whether the glob excludes the path"
            )
        }
        try registry.define("the files scanned are:") { world, context in
            let expected = try context.dataTable().singleColumn().map { [$0] }
            try expectEqual(rows: world.requireScan().files.map { [$0] }, expected, what: "The files scanned")
        }
    }

    private static func defineCloneChecks(in registry: inout Registry) throws {
        try registry.define("the clones reported are:") { world, context in
            let expected = try context.dataTable().singleColumn().map { [$0] }
            let actual = try world.requireScan().reported.map { [CloneTable.instances(of: $0)] }
            try expectEqual(rows: actual, expected, what: "The clones reported")
        }
        try registry.define("no clones are reported") { world, _ in
            let actual = try world.requireScan().reported.map { [CloneTable.instances(of: $0)] }
            try expectEqual(rows: actual, [], what: "The clones reported")
        }
    }

    private static func defineReportChecks(in registry: inout Registry) throws {
        try registry.define("the cross-project clones reported are:") { world, context in
            guard let clones = try world.requireScan().crossProject else {
                throw StepFailure("The last scan was without --cross-project, so no clone has a group.")
            }
            let actual = clones.map { clone in
                [
                    group(for: clone.kind),
                    clone.projects.joined(separator: " + "),
                    CloneTable.instances(of: clone.cloneClass),
                ]
            }
            try expectClones(actual, context.dataTable(), columns: ["group", "projects", "instances"])
        }
        try registry.define("the passes that found the clones are:") { world, context in
            let actual = try world.requireScan().reported.map { [$0.pass.label, CloneTable.instances(of: $0)] }
            try expectClones(actual, context.dataTable(), columns: ["pass", "instances"])
        }
        try registry.define("the JSON report's clones are:") { world, context in
            try expectClones(
                ReportedClones.inJSON(of: world.requireScan()),
                context.dataTable(),
                columns: ["pass", "instances"]
            )
        }
        try registry.define("the SARIF report's clones are:") { world, context in
            try expectClones(
                ReportedClones.inSARIF(of: world.requireScan()),
                context.dataTable(),
                columns: ["rule", "instances"]
            )
        }
    }

    private static func defineBaselines(in registry: inout Registry) throws {
        try registry.define("the project's clones are recorded as the baseline") { world, _ in
            try world.scan()
            try world.recordBaseline(of: world.requireScan().reported)
        }
        let recordWithOptions = "the project's clones are recorded as the baseline with the options {string}"
        try registry.define(recordWithOptions) { world, context in
            try world.scan(options: options(context.arguments[0]))
            try world.recordBaseline(of: world.requireScan().reported)
        }
        try registry.define("the baseline records the clone:") { world, context in
            let rows = try CloneTable.rows(of: context.dataTable())
            try world.recordBaseline(of: rows.map(\.clone))
        }
        try registry.define("the number of clones the baseline suppresses is {int}") { world, context in
            guard let suppressed = try world.requireScan().suppressed else {
                throw StepFailure("The last scan wasn't against the baseline, so it suppressed nothing.")
            }
            try expectEqual(suppressed, int(context.arguments[0]), what: "The number of clones suppressed")
        }
        try registry.define("the baseline knows these clones:") { world, context in
            let baseline = try world.requireBaseline()
            let table = try context.dataTable()
            let rows = try CloneTable.rows(of: table, extraColumn: "known")
            let expected = try rows.map { $0.cells + [word(for: try yesOrNo($0.extra))] }
            let actual = rows.map { row in
                row.cells + [word(for: baseline.partition([row.clone]).new.isEmpty)]
            }
            try expectEqual(rows: actual, expected, what: "The clones the baseline knows", header: table.header)
        }
    }

    // MARK: Reading a parameter

    private static func options(_ value: ParameterValue) -> [String] {
        value.text.split(separator: " ").map(String.init)
    }

    static func int(_ value: ParameterValue) throws -> Int {
        guard case let .int(number) = value else {
            throw StepFailure("Expected a whole number, not \"\(value.text)\".")
        }
        return number
    }

    /// The rows under the header of `table`, whose columns have to be `columns`,
    /// are the clones in `actual`.
    private static func expectClones(_ actual: [[String]], _ table: DataTable, columns: [String]) throws {
        try expect(
            table.header == columns,
            "The table's columns are \(columns.joined(separator: ", ")), in that order, "
                + "not \((table.header ?? []).joined(separator: ", "))."
        )
        try expectEqual(rows: actual, Array(table.rows.dropFirst()), what: "The clones reported", header: columns)
    }

    private static func group(for kind: CrossProjectKind) -> String {
        switch kind {
        case .hoistCandidate:
            return "hoist candidate"

        case .duplicatedFromShared:
            return "duplicated from shared"
        }
    }

    private static func yesOrNo(_ text: String) throws -> Bool {
        switch text {
        case "yes":
            return true

        case "no":
            return false

        default:
            throw StepFailure("The answer is yes or no, not \"\(text)\".")
        }
    }

    private static func word(for answer: Bool) -> String {
        answer ? "yes" : "no"
    }
}
