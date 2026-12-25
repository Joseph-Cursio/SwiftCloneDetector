//
//  FragmentNestingTests.swift
//  SwiftCloneDetectorKitTests
//
//  Which fragments lie inside a piece of code, and which kind of code each is.
//

@testable import SwiftCloneDetectorKit
import SwiftParser
import SwiftSyntax
import Testing

@Suite("FragmentNesting")
struct FragmentNestingTests {
    // SwiftSyntax has a `SourceRange` too.
    private func range(_ file: Int, _ start: Int, _ end: Int) -> SwiftCloneDetectorKit.SourceRange {
        SwiftCloneDetectorKit.SourceRange(fileIndex: file, startOffset: start, endOffset: end)
    }

    @Test("ranges overlap when they have code in common")
    func overlaps() {
        let base = range(0, 10, 20)
        #expect(base.overlaps(base))
        #expect(base.overlaps(range(0, 12, 15)))
        #expect(range(0, 12, 15).overlaps(base))
        #expect(base.overlaps(range(0, 19, 30)))
        #expect(base.overlaps(range(0, 20, 30)) == false)
        #expect(range(0, 0, 10).overlaps(base) == false)
        #expect(base.overlaps(range(1, 10, 20)) == false)
    }

    @Test("the fragments inside a range are found, whatever their order")
    func inside() {
        let ranges = [
            range(1, 0, 50), range(0, 40, 50), range(0, 0, 100), range(0, 10, 60),
            range(0, 10, 20), range(0, 60, 70), range(0, 10, 60), range(1, 10, 20),
        ]
        let nesting = FragmentNesting(of: ranges.enumerated().map { (index: $0.offset, range: $0.element) })
        #expect(nesting.fragments(inside: range(0, 10, 60)).sorted() == [1, 4])
        #expect(nesting.fragments(inside: range(0, 0, 100)).sorted() == [1, 3, 4, 5, 6])
        #expect(nesting.fragments(inside: range(1, 0, 50)) == [7])
        #expect(nesting.fragments(inside: range(0, 10, 20)).isEmpty)
        #expect(nesting.fragments(inside: range(2, 0, 100)).isEmpty)
        #expect(FragmentNesting(of: []).fragments(inside: range(0, 0, 100)).isEmpty)
    }

    @Test(
        "a statement or a member goes by what it is",
        arguments: [
            ("func one() {}", SyntaxKind.functionDecl),
            ("while true {}", .whileStmt),
            ("outer: while true {}", .whileStmt),
            ("if true {}", .ifExpr),
            ("switch one { default: break }", .switchExpr),
            ("one()", .functionCallExpr),
        ]
    )
    func construct(source: String, kind: SyntaxKind) throws {
        let item = try #require(Parser.parse(source: source).statements.first)
        #expect(FragmentSpan(fileIndex: 0, node: Syntax(item), mass: 1).construct == kind)
    }

    @Test("a member of a type goes by its declaration, and any other node by its own kind")
    func members() throws {
        let item = try #require(Parser.parse(source: "struct One { var two = 2 }").statements.first)
        let type = try #require(item.item.as(StructDeclSyntax.self))
        let member = try #require(type.memberBlock.members.first)
        #expect(FragmentSpan(fileIndex: 0, node: Syntax(member), mass: 1).construct == .variableDecl)
        #expect(FragmentSpan(fileIndex: 0, node: Syntax(member.decl), mass: 1).construct == .variableDecl)
    }
}
