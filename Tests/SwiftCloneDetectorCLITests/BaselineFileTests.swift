//
//  BaselineFileTests.swift
//  SwiftCloneDetectorCLITests
//
//  Covers what a command does with the baseline file it is given, up to the
//  report: which versions it takes, and which clones it leaves out.
//

import Foundation
@testable import swift_clone_detector
import SwiftCloneDetectorKit
import Testing

@Suite("Baseline file")
struct BaselineFileTests {
    private let file = FileManager.default.temporaryDirectory
        .appendingPathComponent("baseline-\(UUID().uuidString).json")

    private func withFile(_ contents: Data, _ body: () throws -> Void) throws {
        try contents.write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        try body()
    }

    private func error(from body: () throws -> Void) -> String? {
        do {
            try body()
            return nil
        } catch {
            return CloneDetectorCommand.message(for: error)
        }
    }

    // Version 1 has fingerprints without the code, and version 2 has a near-miss clone's
    // similarity in them: some or all of them wouldn't match.
    @Test("a baseline of an earlier version is refused with what to do", arguments: 1..<Baseline.currentVersion)
    func refusesAnEarlierVersion(_ version: Int) throws {
        let old = Baseline(clones: [], version: version)
        try withFile(makeEncoder().encode(old)) {
            let message = error { _ = try loadBaseline(at: file.path) }
            #expect(message?.contains("is version \(version)") == true)
            #expect(message?.contains("Regenerate it with --write-baseline") == true)
        }
    }

    @Test("both modes report a clone that shares the fingerprint of a known one")
    func countsClonesInBothModes() throws {
        let clones = [1, 11].map { line in
            CloneClass(
                mass: 40,
                instances: ["App1/A.swift", "App2/A.swift"].map { path in
                    CloneInstance(path: path, startLine: line, startColumn: 1, endLine: line + 5, endColumn: 1)
                },
                codeHashes: [1, 1]
            )
        }
        let roots = ["App1", "App2"].map { ProjectRoot(name: $0, path: $0) }
        let cross = CrossProjectAnalyzer(roots: roots).analyze(clones)
        let command = try CloneDetectorCommand.parse(["--baseline", file.path, "App1"])

        try withFile(makeEncoder().encode(Baseline(classes: [clones[0]]))) {
            let one = try command.applyBaseline([clones[0]])
            #expect(one.reported.isEmpty)
            #expect(one.suppressed == 1)
            #expect(try command.applyBaseline(clones).reported.count == 2)

            #expect(try command.applyBaselineCross([cross[0]]).reported.isEmpty)
            let both = try command.applyBaselineCross(cross)
            #expect(both.reported.count == 2)
            #expect(both.suppressed == 0)
        }
    }
}
