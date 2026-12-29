//
//  Terminal.swift
//  SwiftCloneDetectorSpecs
//
//  Runs the built tool as a program of its own, for what a scan inside the test's
//  process can't show: what it prints, how it exits, and the files it writes.
//

import Foundation
import Gherkin
import SwiftCloneDetectorKit

enum Terminal {
    /// What one run of the tool did.
    struct Run {
        let exitCode: Int
        /// All it printed on standard output, without the last newline.
        let output: String
        /// All it printed on standard error.
        let errors: String
    }

    /// Marks the bundle the tests are in.
    private final class Marker {}

    /// Run the tool with `arguments` in `folder`, and wait for it to end.
    static func run(_ arguments: [String], in folder: URL) throws -> Run {
        let logs = FileManager.default.temporaryDirectory
            .appendingPathComponent("SwiftCloneDetectorSpecs-run-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: logs, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: logs) }

        // Files, as a pipe that nobody reads while the tool runs could fill up.
        let output = logs.appendingPathComponent("output")
        let errors = logs.appendingPathComponent("errors")
        for log in [output, errors] {
            try Data().write(to: log)
        }

        let process = Process()
        process.executableURL = try tool()
        process.arguments = arguments
        process.currentDirectoryURL = folder
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = try FileHandle(forWritingTo: output)
        process.standardError = try FileHandle(forWritingTo: errors)
        try process.run()
        process.waitUntilExit()
        try expect(process.terminationReason == .exit, "The tool crashed, with signal \(process.terminationStatus).")

        return Run(
            exitCode: Int(process.terminationStatus),
            output: try withoutLastNewline(String(contentsOf: output, encoding: .utf8)),
            errors: try String(contentsOf: errors, encoding: .utf8)
        )
    }

    /// The tool is built with the tests, into the folder their bundle is in.
    private static func tool() throws -> URL {
        let tool = Bundle(for: Marker.self).bundleURL
            .deletingLastPathComponent()
            .appendingPathComponent(ToolInfo.name)
        try expect(
            FileManager.default.isExecutableFile(atPath: tool.path),
            "The tool isn't built: there is no \(tool.path)."
        )
        return tool
    }

    private static func withoutLastNewline(_ text: String) -> String {
        text.hasSuffix("\n") ? String(text.dropLast()) : text
    }
}
