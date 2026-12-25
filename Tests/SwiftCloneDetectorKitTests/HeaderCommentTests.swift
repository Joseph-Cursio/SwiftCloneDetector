//
//  HeaderCommentTests.swift
//  SwiftCloneDetectorKitTests
//
//  Which comments stand above a file's code, and where one ends.
//

@testable import SwiftCloneDetectorKit
import Testing

@Suite("HeaderComment")
struct HeaderCommentTests {
    private func texts(_ source: String) -> [String] {
        HeaderComment.all(in: source).map(\.text)
    }

    @Test("the comments end where the code starts")
    func endsAtCode() {
        #expect(texts("#!/usr/bin/swift\n// One.\n\n/* Two. */ let three = 3 // Four.\n// Five.") == ["One.", "Two. "])
        #expect(texts("*/ let one = 1").isEmpty)
        #expect(texts("").isEmpty)
    }

    @Test("a block comment ends at its own end, whatever its lines start with")
    func blockComments() {
        #expect(texts("/*\nOne.\n * Two.\n\nlet three = 3\n*/\nlet four = 4") == ["One.", "Two.", "let three = 3"])
        #expect(texts("/* One /* two */\nThree. */\n// Four.\nlet five = 5") == ["One /* two */", "Three. ", "Four."])
        #expect(texts("/**/ // One.\n/***/ // Two.") == ["One.", "Two."])
        #expect(texts("/* One. */ /* Two. */") == ["One. ", "Two. "])
        #expect(texts("/* One.") == ["One."])
    }

    @Test("three slashes or two stars make a documentation comment")
    func documentation() {
        let source = "// a\n/// B\n//// C\n/* D */\n/** E */\n/*** F */\n/**/\n/** G\nH */"
        let comments = HeaderComment.all(in: source)
        #expect(comments.filter(\.isDocumentation).map(\.text) == ["B", "E ", "G", "H "])
    }

    @Test("a sentence runs on to a line that starts with a small letter")
    func sentences() {
        #expect(texts("// One two\n// three.\n// Four five\n// Six") == ["One two\nthree.", "Four five", "Six"])
        #expect(texts("// One two\n//\n// three") == ["One two", "three"])
        #expect(texts("// One two\n\n// three") == ["One two", "three"])
        #expect(texts("// One two\n/// three") == ["One two", "three"])
        #expect(texts("/* One two */\n/* three */") == ["One two ", "three "])
        #expect(texts("// Note: one two\n// three") == ["Note: one two\nthree"])
    }

    @Test(
        "no sentence runs on from a line that isn't one",
        arguments: [
            "Model.swift",
            "swiftlint:disable all",
            "swift-tools-version: 6.1",
            "Copyright 2026 A Company",
            "© 2026 A Company",
            "(c) 2026 A Company",
            "Created by A Person on 1/2/26",
        ]
    )
    func noSentence(line: String) {
        #expect(texts("// \(line)\n// three") == [line, "three"])
    }

    @Test("a code example is left out")
    func codeExamples() {
        #expect(texts("/// One.\n/// ```\n/// two\n/// ```\n/// three") == ["One.", "three"])
        #expect(texts("/// One.\n/// ~~~\n/// ```\n/// two\n/// ~~~\n/// three") == ["One.", "three"])
        #expect(texts("/// ````\n/// ```\n/// one\n/// ````\n/// two") == ["two"])
        #expect(texts("/** ``` */\n// One.") == ["One."])
    }

    @Test("a line far in is a code example only below a blank line of documentation")
    func indentedExamples() {
        #expect(texts("/// One.\n///\n///     two\n///     three\n/// Four.") == ["One.", "Four."])
        #expect(texts("/// One.\n///     Two.") == ["One.", "Two."])
        #expect(texts("///\n///     One.") == ["One."])
        #expect(texts("// One.\n//\n//     Two.") == ["One.", "Two."])
    }

    @Test("only documentation with no blank line above a declaration describes it")
    func describesDeclaration() {
        func describing(_ source: String) -> [String] {
            HeaderComment.all(in: source).filter(\.describesDeclaration).map(\.text)
        }
        #expect(describing("/// One.\n\n/// Two.\n///\n/// Three.\nstruct Four {}") == ["Two.", "Three."])
        #expect(describing("/// One.\n// swiftlint:disable:next two\nstruct Three {}") == ["One."])
        #expect(describing("/**\n One.\n\n Two.\n */\nstruct Three {}") == ["One.", "Two."])
        #expect(describing("/// One.") == ["One."])
        #expect(describing("/// One.\n\nstruct Two {}").isEmpty)
        #expect(describing("/// One.\n@testable import Two").isEmpty)
        #expect(describing("/// One.\n#if DEBUG").isEmpty)
        #expect(describing("// One.\nstruct Two {}").isEmpty)
    }
}
