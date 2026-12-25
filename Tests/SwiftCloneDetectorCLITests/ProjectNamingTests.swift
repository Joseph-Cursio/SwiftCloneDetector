//
//  ProjectNamingTests.swift
//  SwiftCloneDetectorCLITests
//
//  How --cross-project names the roots it is given: by their last folder, with as
//  much of the path before it as it takes to tell two roots apart.
//

@testable import swift_clone_detector
import SwiftCloneDetectorKit
import Testing

@Suite("ProjectNaming")
struct ProjectNamingTests {
    @Test(
        "a project is named by as little of its path as tells it apart",
        arguments: [
            (["/work/App1", "/work/App2"], ["App1", "App2"]),
            (["/work/App1/Sources", "/work/App2/Sources"], ["App1/Sources", "App2/Sources"]),
            (["a/Kit/Sources", "b/Kit/Sources"], ["a/Kit/Sources", "b/Kit/Sources"]),
            // Only the ones that clash get longer.
            (["App1/Sources", "App2/Sources/", "Tool"], ["App1/Sources", "App2/Sources", "Tool"]),
            // A path that is the end of another has nothing more to add.
            (["Sources", "App/Sources"], ["Sources", "App/Sources"]),
            // One root given twice is one project, with nothing to tell apart.
            (["work/App", "work/App/"], ["App", "App"]),
            ([".", "/"], [".", "/"]),
        ]
    )
    func names(paths: [String], expected: [String]) {
        #expect(projectRoots(consumers: paths, shared: []).map(\.name) == expected)
    }

    @Test("a shared root and a consumer are told apart too")
    func sharedAndConsumer() {
        let roots = projectRoots(consumers: ["App/Sources"], shared: ["Lib/Sources"])
        #expect(roots.map(\.name) == ["App/Sources", "Lib/Sources"])
        #expect(roots.map(\.isShared) == [false, true])
    }

    // The two calls `runCrossProject()` makes to get from its arguments to a report.
    @Test("a clone across two roots with one folder name is reported, naming both")
    func cloneAcrossSameNamedRoots() {
        let instances = ["App1/Sources/A.swift", "App2/Sources/A.swift"].map { path in
            CloneInstance(path: path, startLine: 1, startColumn: 1, endLine: 10, endColumn: 1)
        }
        let roots = projectRoots(consumers: ["App1/Sources", "App2/Sources"], shared: [])
        let cloneClass = CloneClass(mass: 40, instances: instances, codeHashes: instances.map { _ in 1 })
        let cross = CrossProjectAnalyzer(roots: roots).analyze([cloneClass])
        #expect(cross.map(\.projects) == [["App1/Sources", "App2/Sources"]])
    }
}
