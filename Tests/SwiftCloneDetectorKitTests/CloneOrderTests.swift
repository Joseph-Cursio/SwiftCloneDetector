//
//  CloneOrderTests.swift
//  SwiftCloneDetectorKitTests
//
//  The order of clones settles every tie. One it leaves open would be settled by
//  the order of a dictionary, which is another one each time the tool runs, so a
//  test of what a finder reports can pass by chance.
//

@testable import SwiftCloneDetectorKit
import SwiftParser
import SwiftSyntax
import Testing

@Suite("Clone order")
struct CloneOrderTests {
    /// A function at the top of a file, and the statement that holds it: two fragments
    /// of one range, the statement one node larger.
    private func nestedSpans(fileIndex: Int) throws -> (statement: FragmentSpan, function: FragmentSpan) {
        let tree = Parser.parse(source: "func run() {\n    start()\n}\n")
        let statement = try #require(tree.statements.first)
        let function = try #require(statement.item.as(FunctionDeclSyntax.self))
        return (
            FragmentSpan(fileIndex: fileIndex, node: Syntax(statement), mass: 11),
            FragmentSpan(fileIndex: fileIndex, node: Syntax(function), mass: 10)
        )
    }

    @Test("of two classes of one size and place, the one with more copies goes first")
    func moreCopiesFirst() throws {
        let first = try nestedSpans(fileIndex: 0)
        let second = try nestedSpans(fileIndex: 1)
        let larger = FragmentSpan(fileIndex: 2, node: second.function.node, mass: 11)
        let statements = CloneOrder(spans: [first.statement, second.statement])
        let functions = CloneOrder(spans: [larger, first.function, second.function])

        #expect(statements.mass == functions.mass)
        #expect(statements.earliest == functions.earliest)
        #expect(functions < statements)
        #expect(!(statements < functions))
    }

    @Test("then the one whose first copy is larger")
    func largerFirstCopy() throws {
        let first = try nestedSpans(fileIndex: 0)
        let second = try nestedSpans(fileIndex: 1)
        let larger = FragmentSpan(fileIndex: 2, node: second.function.node, mass: 11)
        let statements = CloneOrder(spans: [first.statement, second.statement])
        let functions = CloneOrder(spans: [larger, first.function])

        #expect(statements < functions)
        #expect(!(functions < statements))
    }

    // The method is one node larger than the first function, and so is the statement
    // that holds that one. The two statements have only some of the copies the three
    // functions have, so they are dropped before the order matters.
    @Test("near copies in and out of a type that tie are one clone")
    func tiedNearCopies() {
        func save(_ total: String) -> String {
            """
            func save() {
                let total = \(total)
                for item in items {
                    store.add(item, total)
                    log(item)
                }
            }
            """
        }
        let sources = [
            SourceInput(path: "a.swift", text: save("items.count + a.b")),
            SourceInput(path: "b.swift", text: save("items.count")),
            SourceInput(path: "c.swift", text: "struct Box {\n\(save("items.count + (1)"))\n}"),
        ]
        let found = NearMissFinder(minMass: 20).find(in: sources)
        #expect(found.map(\.instances.count) == [3])
    }
}
