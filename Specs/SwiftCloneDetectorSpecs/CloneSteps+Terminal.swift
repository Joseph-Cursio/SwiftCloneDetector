//
//  CloneSteps+Terminal.swift
//  SwiftCloneDetectorSpecs
//
//  The steps about the tool as a program: the files it is given beside the Swift
//  ones, what it prints, and how it exits.
//

import Gherkin

extension CloneSteps {
    private static let columns = ["key", "value"]

    static func defineTerminal(in registry: inout Registry) throws {
        try registry.define("the baseline file {string}:") { world, context in
            try world.writeBaselineFile(context.docString().content, to: context.arguments[0].text)
        }
        try registry.define("the file {string} is deleted") { world, context in
            try world.delete(context.arguments[0].text)
        }
        try registry.define("{string} is run in a terminal") { world, context in
            try world.runInTerminal(context.arguments[0].text)
        }
        try registry.define("the exit code is {int}") { world, context in
            let run = try world.requireRun()
            try expectEqual(run.exitCode, int(context.arguments[0]), what: "The exit code")
        }
        try registry.define("it prints:") { world, context in
            let run = try world.requireRun()
            try expectEqual(run.output, context.docString().content, what: "What the tool printed")
        }
        try registry.define("the error is {string}") { world, context in
            let run = try world.requireRun()
            let first = run.errors.split(separator: "\n").first.map(String.init) ?? ""
            try expectEqual(first, "Error: \(context.arguments[0].text)", what: "The first line of the errors")
        }
        try registry.define("the JSON it prints holds:") { world, context in
            let values = try JSONValues(world.requireRun().output, source: "What the tool printed")
            try expectValues(values, context.dataTable())
        }
        try registry.define("the baseline file {string} holds:") { world, context in
            let path = context.arguments[0].text
            try expectValues(JSONValues(world.read(path), source: path), context.dataTable())
        }
    }

    private static func expectValues(_ values: JSONValues, _ table: DataTable) throws {
        try expect(
            table.header == columns,
            "The table's columns are \(columns.joined(separator: ", ")), in that order."
        )
        let expected = Array(table.rows.dropFirst())
        try expect(!expected.isEmpty, "The table has no values, only a header.")
        let actual = try expected.map { [$0[0], try values.text(at: $0[0])] }
        try expectEqual(rows: actual, expected, what: "The values", header: columns)
    }
}
