//
//  CrossProjectAnalyzerTests.swift
//  SwiftCloneDetectorKitTests
//
//  Covers file→project mapping, the ≥2-project filter, and hoist vs
//  duplicated-from-shared classification.
//

@testable import SwiftCloneDetectorKit
import Testing

@Suite("CrossProjectAnalyzer")
struct CrossProjectAnalyzerTests {
    private let roots = [
        ProjectRoot(name: "LintStudioUI", path: "/work/LintStudioUI", isShared: true),
        ProjectRoot(name: "SwiftLintRuleStudio", path: "/work/SwiftLintRuleStudio"),
        ProjectRoot(name: "SwiftProjectLint", path: "/work/SwiftProjectLint"),
        ProjectRoot(name: "SwiftFormatLint", path: "/work/SwiftFormatLint"),
    ]

    private func cloneClass(_ paths: [String]) -> CloneClass {
        let instances = paths.map { path in
            CloneInstance(path: path, startLine: 1, startColumn: 1, endLine: 10, endColumn: 1)
        }
        return CloneClass(mass: 40, instances: instances, codeHashes: paths.map { _ in 1 })
    }

    @Test("maps a file to its owning project by path prefix")
    func mapsFileToProject() {
        let analyzer = CrossProjectAnalyzer(roots: roots)
        #expect(analyzer.project(for: "/work/SwiftProjectLint/Sources/App.swift")?.name == "SwiftProjectLint")
        #expect(analyzer.project(for: "/work/LintStudioUI/Sources/View.swift")?.name == "LintStudioUI")
        #expect(analyzer.project(for: "/elsewhere/Other/File.swift") == nil)
    }

    @Test("does not match a sibling whose name shares a prefix")
    func respectsComponentBoundaries() {
        let analyzer = CrossProjectAnalyzer(roots: [
            ProjectRoot(name: "Lint", path: "/work/Lint")
        ])
        // "/work/LintStudioUI/..." must not be claimed by the "/work/Lint" root.
        #expect(analyzer.project(for: "/work/LintStudioUI/Sources/View.swift") == nil)
    }

    @Test("flags code duplicated across two consumers as a hoist candidate")
    func hoistCandidateAcrossConsumers() {
        let analyzer = CrossProjectAnalyzer(roots: roots)
        let classes = [
            cloneClass([
                "/work/SwiftLintRuleStudio/Sources/Badge.swift",
                "/work/SwiftProjectLint/Sources/Badge.swift",
            ]),
        ]
        let cross = analyzer.analyze(classes)
        #expect(cross.count == 1)
        #expect(cross.first?.kind == .hoistCandidate)
        #expect(cross.first?.projects == ["SwiftLintRuleStudio", "SwiftProjectLint"])
    }

    @Test("flags a consumer copy of shared code as duplicated-from-shared")
    func duplicatedFromShared() {
        let analyzer = CrossProjectAnalyzer(roots: roots)
        let classes = [
            cloneClass([
                "/work/LintStudioUI/Sources/Badge.swift",
                "/work/SwiftFormatLint/Sources/Badge.swift",
            ]),
        ]
        let cross = analyzer.analyze(classes)
        #expect(cross.first?.kind == .duplicatedFromShared)
    }

    @Test("shared involvement wins even when several consumers also copied it")
    func sharedWinsOverMultipleConsumers() {
        let analyzer = CrossProjectAnalyzer(roots: roots)
        let classes = [
            cloneClass([
                "/work/LintStudioUI/Sources/Badge.swift",
                "/work/SwiftProjectLint/Sources/Badge.swift",
                "/work/SwiftFormatLint/Sources/Badge.swift",
            ]),
        ]
        let cross = analyzer.analyze(classes)
        #expect(cross.first?.kind == .duplicatedFromShared)
        #expect(cross.first?.projects.count == 3)
    }

    @Test("drops duplication confined to a single project")
    func dropsIntraProjectDuplication() {
        let analyzer = CrossProjectAnalyzer(roots: roots)
        let classes = [
            cloneClass([
                "/work/SwiftProjectLint/Sources/A.swift",
                "/work/SwiftProjectLint/Sources/B.swift",
            ]),
        ]
        #expect(analyzer.analyze(classes).isEmpty)
    }

    // Projects were once told apart by name alone, so these two counted as one and
    // the clone was dropped as confined to it.
    @Test("two projects with one name are still two projects")
    func tellsSameNamedProjectsApart() {
        let analyzer = CrossProjectAnalyzer(roots: [
            ProjectRoot(name: "Sources", path: "/work/App1/Sources"),
            ProjectRoot(name: "Sources", path: "/work/App2/Sources"),
        ])
        let cross = analyzer.analyze([
            cloneClass(["/work/App1/Sources/A.swift", "/work/App2/Sources/A.swift"]),
        ])
        #expect(cross.map(\.projects) == [["Sources", "Sources"]])
        #expect(cross.first?.kind == .hoistCandidate)
    }

    // Both orders: the last instance of a name used to decide whether it was shared.
    @Test("a shared project counts as shared beside consumers of its name", arguments: [false, true])
    func sharedKeepsItsKind(reversed: Bool) {
        let analyzer = CrossProjectAnalyzer(roots: [
            ProjectRoot(name: "Sources", path: "/work/Lib/Sources", isShared: true),
            ProjectRoot(name: "Sources", path: "/work/App/Sources"),
            ProjectRoot(name: "Tool", path: "/work/Tool"),
        ])
        let paths = ["/work/Lib/Sources/A.swift", "/work/App/Sources/A.swift", "/work/Tool/A.swift"]
        let cross = analyzer.analyze([cloneClass(reversed ? paths.reversed() : paths)])
        #expect(cross.map(\.kind) == [.duplicatedFromShared])
        #expect(cross.first?.projects == ["Sources", "Sources", "Tool"])
    }

    @Test("a root given twice is one project")
    func repeatedRootIsOneProject() {
        let analyzer = CrossProjectAnalyzer(roots: [
            ProjectRoot(name: "App", path: "/work/App"),
            ProjectRoot(name: "App", path: "/work/App/"),
        ])
        #expect(analyzer.analyze([cloneClass(["/work/App/A.swift", "/work/App/B.swift"])]).isEmpty)
    }

    @Test("ignores instances outside every known project root")
    func ignoresUnknownFiles() {
        let analyzer = CrossProjectAnalyzer(roots: roots)
        // One known consumer + one stray file: only one project, so not cross-project.
        let classes = [
            cloneClass([
                "/work/SwiftProjectLint/Sources/A.swift",
                "/tmp/scratch/A.swift",
            ]),
        ]
        #expect(analyzer.analyze(classes).isEmpty)
    }
}
