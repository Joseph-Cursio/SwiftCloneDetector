//
//  TextReportTests.swift
//  SwiftCloneDetectorCLITests
//
//  How the console report says which pass found a clone: a run of one pass gives the
//  type of clone it finds, and a run of several labels each clone instead.
//

@testable import swift_clone_detector
import SwiftCloneDetectorKit
import Testing

@Suite("Text report")
struct TextReportTests {
    private let roots = ["App1", "App2"].map { ProjectRoot(name: $0, path: $0) }

    private func clone(_ pass: DetectionPass) -> CloneClass {
        CloneClass(
            mass: 40,
            instances: ["App1/A.swift", "App2/B.swift"].map { path in
                CloneInstance(path: path, startLine: 1, startColumn: 1, endLine: 5, endColumn: 2)
            },
            codeHashes: pass == .nearMiss ? [1, 2] : [1, 1],
            similarity: pass == .nearMiss ? 0.97 : nil,
            pass: pass
        )
    }

    private func crossClone(_ pass: DetectionPass, _ kind: CrossProjectKind = .hoistCandidate) -> CrossProjectClone {
        CrossProjectClone(cloneClass: clone(pass), projects: ["App1", "App2"], kind: kind)
    }

    @Test("a run of several passes labels each clone")
    func severalPasses() {
        let clones = [clone(.nearMiss), clone(.subtree), clone(.sequence), clone(.subtree)]
        #expect(textReport(clones, fileCount: 2, passes: DetectionPass.allCases) == """

        Clone #1 — 2 instances, 40 nodes (~5 lines), 97% similar [near-miss]:
          App1/A.swift:1-5
          App2/B.swift:1-5

        Clone #2 — 2 instances, 40 nodes (~5 lines) [exact]:
          App1/A.swift:1-5
          App2/B.swift:1-5

        Clone #3 — 2 instances, 40 nodes (~5 lines) [sequence]:
          App1/A.swift:1-5
          App2/B.swift:1-5

        Clone #4 — 2 instances, 40 nodes (~5 lines) [exact]:
          App1/A.swift:1-5
          App2/B.swift:1-5

        Found 4 clone class(es) across 2 file(s); ~20 duplicated line(s).
          1 near-miss, 1 sequence, 2 exact — each pass sees shapes the others cannot.
        """)
    }

    @Test("a run of several passes labels each clone, even if they are all from one")
    func severalPassesFindOne() {
        let found = textReport([clone(.nearMiss)], fileCount: 2, passes: DetectionPass.allCases)
        #expect(found.contains("97% similar [near-miss]:"))
        #expect(found.contains("Found 1 clone class(es)"))
        #expect(found.contains("\n  1 near-miss — each pass"))
    }

    @Test("a run of one pass gives the type of clone instead", arguments: [
        (DetectionPass.subtree, "Type-1/2"),
        (.sequence, "Type-1/2"),
        (.nearMiss, "Type-3 near-miss"),
    ])
    func onePass(pass: DetectionPass, type: String) {
        let found = textReport([clone(pass)], fileCount: 2, passes: [pass])
        #expect(found.contains("Found 1 \(type) clone class(es)"))
        #expect(found.contains("[") == false)
        #expect(textReport([], fileCount: 2, passes: [pass]) == "No \(type) clones found across 2 file(s).")
    }

    @Test("several passes that find nothing name no type")
    func severalPassesFindNothing() {
        let passes = DetectionPass.allCases
        #expect(textReport([], fileCount: 2, passes: passes) == "No clones found across 2 file(s).")
        #expect(textReportCrossProject([], roots: roots, fileCount: 2, passes: passes)
            == "No cross-project clones found across 2 file(s) in 2 project(s).")
    }

    @Test("a cross-project run of several passes labels each clone")
    func crossProjectSeveralPasses() {
        let shared = roots + [ProjectRoot(name: "Kit", path: "Kit", isShared: true)]
        let clones = [
            crossClone(.nearMiss),
            crossClone(.subtree, .duplicatedFromShared),
            crossClone(.sequence),
        ]
        #expect(textReportCrossProject(clones, roots: shared, fileCount: 2, passes: DetectionPass.allCases) == """

        HOIST CANDIDATES — duplicated across consumers, extract into Kit:
          #1 — 2 instances, 40 nodes (~5 lines), in App1 + App2, 97% similar [near-miss]
              App1/A.swift:1-5
              App2/B.swift:1-5
          #2 — 2 instances, 40 nodes (~5 lines), in App1 + App2 [sequence]
              App1/A.swift:1-5
              App2/B.swift:1-5

        DUPLICATED FROM SHARED — a consumer re-copied Kit; import it instead:
          #1 — 2 instances, 40 nodes (~5 lines), in App1 + App2 [exact]
              App1/A.swift:1-5
              App2/B.swift:1-5

        Found 3 cross-project clone class(es): 2 to hoist, 1 re-copied from shared.
        """)
    }

    @Test("a cross-project run of one pass gives the type of clone instead")
    func crossProjectOnePass() {
        let found = textReportCrossProject([crossClone(.nearMiss)], roots: roots, fileCount: 2, passes: [.nearMiss])
        #expect(found.contains("Found 1 cross-project Type-3 near-miss clone class(es)"))
        #expect(found.contains("[") == false)
    }
}
