//
//  CloneWorld.swift
//  SwiftCloneDetectorSpecs
//
//  What one scenario has set up and found.
//

import ArgumentParser
import Foundation
import Gherkin
@testable import swift_clone_detector
import SwiftCloneDetectorKit
import SwiftParser

/// The state a scenario builds up. Each scenario gets its own, with a temporary
/// folder of its own for its project, so scenarios can run in parallel.
///
/// A scan makes the calls `CloneDetectorCommand.run()` makes, up to the report.
/// It doesn't call `run()`, which prints: the CLI's integration tests capture
/// the process's stdout, and a scenario running beside them would write into it.
final class CloneWorld {
    /// What a scan found.
    struct Scan {
        /// The files it read, in path order, relative to the project.
        let files: [String]
        /// The clones it reports, largest first, relative to the project.
        let reported: [CloneClass]
        /// How many more it found that the baseline already has, or nil for a
        /// scan without one.
        let suppressed: Int?
        /// The clones it reports with their projects, or nil for a scan without
        /// --cross-project.
        let crossProject: [CrossProjectClone]?
        /// Whether the report would call every clone a near miss.
        let nearMiss: Bool
    }

    /// The text of the one file a scenario about a single file gives.
    private(set) var file: String?
    /// The baseline a scenario recorded.
    private(set) var baseline: Baseline?
    /// What the last scan found, or nil once a file has changed since.
    private(set) var scan: Scan?

    /// The project's folder, made when its first file is written.
    private let project = FileManager.default.temporaryDirectory
        .appendingPathComponent("SwiftCloneDetectorSpecs-\(UUID().uuidString)")

    deinit {
        try? FileManager.default.removeItem(at: project)
    }

    // MARK: The files

    func give(file text: String) throws {
        try requireSwift(text)
        file = text
    }

    func write(_ text: String, to path: String) throws {
        try requireSwift(text)
        try write(Data(text.utf8), to: path)
    }

    /// Write `text` as an editor set to Latin-1 would save it.
    func writeLatin1(_ text: String, to path: String) throws {
        try requireSwift(text)
        guard let data = text.data(using: .isoLatin1) else {
            throw StepFailure("The Swift file has a character that Latin-1 doesn't.")
        }
        try expect(
            String(data: data, encoding: .utf8) == nil,
            "The Swift file is the same in Latin-1 and UTF-8: it needs a character such as é."
        )
        try write(data, to: path)
    }

    private func write(_ data: Data, to path: String) throws {
        let url = project.appendingPathComponent(path)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try data.write(to: url)
        scan = nil
    }

    func change(_ path: String, to text: String) throws {
        try requireFile(at: path)
        try write(text, to: path)
    }

    func rename(_ path: String, to newPath: String) throws {
        try requireFile(at: path)
        try FileManager.default.moveItem(
            at: project.appendingPathComponent(path),
            to: project.appendingPathComponent(newPath)
        )
        scan = nil
    }

    // MARK: Scanning

    /// Scan `path`, relative to the project and empty for all of it, with the
    /// command line's `options`.
    func scan(_ path: String = "", options: [String] = [], againstBaseline: Bool = false) throws {
        let command = try parse(options + [path])

        // What the rest of this doesn't do would be ignored without a word.
        try expect(
            command.paths == [path] && !command.crossProject && command.sharedPaths.isEmpty
                && command.baselinePath == nil && command.writeBaselinePath == nil,
            "A scan here takes no other path, and not --cross-project, --shared, --baseline or --write-baseline."
        )
        try scan(command, baseline: againstBaseline ? requireBaseline() : nil)
    }

    /// Scan as a command line run in the project's folder does.
    func run(_ commandLine: String) throws {
        let words = commandLine.split(separator: " ").map(String.init)
        try expect(words.first == ToolInfo.name, "A command line starts with \(ToolInfo.name).")
        let command = try parse(Array(words.dropFirst()))
        try expect(
            command.excludePatterns.isEmpty && command.baselinePath == nil && command.writeBaselinePath == nil,
            "A command line here doesn't take --exclude, --baseline or --write-baseline."
        )
        try expect(
            (command.paths + command.sharedPaths).allSatisfy { !$0.hasPrefix("/") && !$0.contains("..") },
            "A path here is in the project's folder, and relative to it."
        )
        try scan(command, baseline: nil)
    }

    private func parse(_ arguments: [String]) throws -> CloneDetectorCommand {
        do {
            return try CloneDetectorCommand.parse(arguments)
        } catch {
            throw StepFailure("The command line is refused: \(CloneDetectorCommand.message(for: error))")
        }
    }

    /// The calls `run()` and `runCrossProject()` make, with the paths taken from
    /// the project's folder, as the tests share one current directory.
    private func scan(_ command: CloneDetectorCommand, baseline: Baseline?) throws {
        let roots = command.crossProject
            ? projectRoots(consumers: command.paths, shared: command.sharedPaths)
            : []
        try expect(
            !command.crossProject || roots.count >= kMinimumProjectRoots,
            "One project is a usage error: --cross-project needs at least two project roots."
        )
        let discovered = loadSwiftFiles(
            paths: command.scanPaths.map { "\(project.path)/\($0)" },
            excluding: command.excludePatterns
        )
        // In path order, as the order the file system lists files in would otherwise
        // decide which of two clones of one size comes first.
        let sources = command.scannable(discovered)
            .map(relativeToProject)
            .sorted { $0.path < $1.path }
        try expect(!sources.isEmpty, "No files are left to scan, which is a usage error: no .swift files found.")

        let found = command.findClones(in: sources)
        let crossProject = command.crossProject ? CrossProjectAnalyzer(roots: roots).analyze(found) : nil
        let split = partitionClasses(
            crossProject?.map(\.cloneClass) ?? found,
            baseline: baseline?.fingerprintSet ?? []
        )
        scan = Scan(
            files: sources.map(\.path),
            reported: split.new,
            suppressed: baseline == nil ? nil : split.known.count,
            crossProject: crossProject,
            nearMiss: command.reportsNearMiss
        )
    }

    // MARK: Baselines

    func recordBaseline(of classes: [CloneClass]) throws {
        try expect(!classes.isEmpty, "There are no clones to record, so the baseline would be empty.")
        baseline = Baseline(classes: classes)
    }

    // MARK: What a step needs an earlier one to have set up

    func requireFile() throws -> String {
        guard let file else {
            throw StepFailure("There is no Swift file yet: a Given step must come before this.")
        }
        return file
    }

    func requireScan() throws -> Scan {
        guard let scan else {
            throw StepFailure("Nothing was scanned yet: a When step must come before this.")
        }
        return scan
    }

    func requireBaseline() throws -> Baseline {
        guard let baseline else {
            throw StepFailure("There is no baseline yet: a Given step must come before this.")
        }
        return baseline
    }

    private func requireFile(at path: String) throws {
        try expect(
            FileManager.default.fileExists(atPath: project.appendingPathComponent(path).path),
            "The project has no file \"\(path)\"."
        )
    }

    /// The parser repairs code that doesn't parse, and the scenario would then be
    /// about the repaired code, not the code it shows.
    private func requireSwift(_ text: String) throws {
        try expect(!Parser.parse(source: text).hasError, "The Swift file doesn't parse.")
    }

    private func relativeToProject(_ source: SourceInput) -> SourceInput {
        SourceInput(path: String(source.path.dropFirst(project.path.count + 1)), text: source.text)
    }
}
