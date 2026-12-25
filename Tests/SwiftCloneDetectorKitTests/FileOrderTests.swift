//
//  FileOrderTests.swift
//  SwiftCloneDetectorKitTests
//
//  The same files give the same report in whatever order a finder gets them, as
//  a file system may list a folder in any order.
//

@testable import SwiftCloneDetectorKit
import Testing

@Suite("File order")
struct FileOrderTests {
    private func finder(for pass: DetectionPass) -> any ClonePass {
        switch pass {
        case .subtree: CloneFinder(minMass: 15)
        case .sequence: SequenceCloneFinder(minMass: 15)
        case .nearMiss: NearMissFinder(minMass: 15)
        }
    }

    // The second shares enough names with either of the others to be a near copy or a
    // copied run, and those two share too few with each other. So it goes with only one.
    private func sources(_ signs: [String]) -> [SourceInput] {
        [
            SourceInput(path: "a.swift", text: function("cart.add(price \(signs[0]) 1)", "show(price, label)")),
            SourceInput(path: "b.swift", text: function("cart.add(price \(signs[1]) 1)", "store(price, key)")),
            SourceInput(path: "c.swift", text: function("queue.add(item \(signs[2]) 1)", "store(item, key)")),
        ]
    }

    private func function(_ first: String, _ second: String) -> String {
        "func run() {\n    \(first)\n    \(second)\n}\n"
    }

    @Test("a pass reports the same for every order of the files", arguments: DetectionPass.allCases)
    func reportIsTheSame(pass: DetectionPass) {
        // Near copies need the code to differ somewhere.
        let files = sources(pass == .nearMiss ? ["+", "-", "*"] : ["+", "+", "+"])
        let orders = [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
        let reports = orders.map { order in
            jsonReport(finder(for: pass).find(in: order.map { files[$0] }), fileCount: files.count, nearMiss: false)
        }
        #expect(reports[0].contains("a.swift"))
        #expect(Set(reports).count == 1)
    }

    // Swift calls the two ways to write é equal, but they can be two files.
    @Test("files are in the order of the bytes of their paths, then of their texts")
    func pathOrder() {
        let files = [
            SourceInput(path: "B.swift", text: ""),
            SourceInput(path: "a.swift", text: "let first = 1"),
            SourceInput(path: "a.swift", text: "let second = 2"),
            SourceInput(path: "e\u{301}.swift", text: "2"),
            SourceInput(path: "\u{e9}.swift", text: "1"),
        ]
        for order in [files, files.reversed()] {
            let sorted = order.sorted(by: SourceInput.areInPathOrder)
            #expect(sorted.map(\.text) == files.map(\.text))
        }
    }
}
