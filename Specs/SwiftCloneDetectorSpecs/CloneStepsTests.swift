//
//  CloneStepsTests.swift
//  SwiftCloneDetectorSpecs
//
//  The step definitions themselves. Each failing scenario here says something
//  false, so the step that checks it must fail: if it passed, a feature that said
//  the same would pass too, and the documentation would be wrong unnoticed. The
//  features are what shows the steps can also pass.
//

import Foundation
import Gherkin
import GherkinTesting
import Testing

@Suite("Steps")
struct CloneStepsTests {
    struct Case: Sendable, CustomTestStringConvertible {
        let testDescription: String
        /// The scenario's steps. The last is the one that must fail.
        let steps: String
        /// Words its failure must hold.
        let message: String
    }

    /// Two files that hold one clone, at lines 1 to 4 of both.
    static let twoCopies = ["A.swift", "B.swift"]
        .map { path in
            """
            Given the Swift file "\(path)":
              \"\"\"
              func fee(for price: Int) -> Int {
                  let base = price * 2
                  return log(base, price)
              }
              \"\"\"

            """
        }
        .joined()

    private static let recorded = """
    Given the baseline records the clone:
      | instances                | mass | code | similarity |
      | A.swift:1-5, B.swift:1-5 | 100  | sum  |            |

    """

    private static let falseClaims: [Case] = [
        Case(
            testDescription: "a hand-written file called generated",
            steps: "Given the Swift file:\n\"\"\"\nstruct Model {}\n\"\"\"\nThen the file is generated: yes",
            message: "expected: yes"
        ),
        Case(
            testDescription: "a generated file called hand-written",
            steps: "Given a Swift file with \"Do not edit.\" on line 3 of its header comment\n"
                + "Then the file is generated: no",
            message: "expected: no"
        ),
        Case(
            testDescription: "a glob that doesn't match",
            steps: "Then the glob \"*Tests.swift\" excludes \"Cart.swift\": yes",
            message: "expected: yes"
        ),
        Case(
            testDescription: "a scanned file left out",
            steps: twoCopies + "When the project is scanned\nThen the files scanned are:\n  | A.swift |",
            message: "the feature has 1 row, and the result has 2 rows"
        ),
        Case(
            testDescription: "a clone at the wrong lines",
            steps: twoCopies + "When the project is scanned\nThen the clones reported are:\n"
                + "  | A.swift:1-4, B.swift:1-3 |",
            message: "+ | A.swift:1-4, B.swift:1-4 |"
        ),
        Case(
            testDescription: "no clones where there is one",
            steps: twoCopies + "When the project is scanned\nThen no clones are reported",
            message: "+ | A.swift:1-4, B.swift:1-4 |"
        ),
        Case(
            testDescription: "the wrong number suppressed",
            steps: twoCopies + "And the project's clones are recorded as the baseline\n"
                + "When the project is scanned against the baseline\n"
                + "Then the number of clones the baseline suppresses is 0",
            message: "actual:   1"
        ),
        Case(
            testDescription: "a known clone called new",
            steps: recorded + """
            Then the baseline knows these clones:
              | instances                | mass | code | similarity | known |
              | A.swift:1-5, B.swift:1-5 | 100  | sum  |            | no    |
            """,
            message: "+ | A.swift:1-5, B.swift:1-5 | 100  | sum  |            | yes   |"
        ),
        Case(
            testDescription: "a new clone called known",
            steps: recorded + """
            Then the baseline knows these clones:
              | instances                | mass | code | similarity | known |
              | A.swift:1-5, B.swift:1-5 | 101  | sum  |            | yes   |
            """,
            message: "+ | A.swift:1-5, B.swift:1-5 | 101  | sum  |            | no    |"
        ),
    ]

    private static let misuses: [Case] = [
        Case(
            testDescription: "Swift that doesn't parse",
            steps: "Given the Swift file:\n\"\"\"\nfunc f( -> Int { 1 }\n\"\"\"",
            message: "doesn't parse"
        ),
        Case(
            testDescription: "an answer that is neither yes nor no",
            steps: "Given the Swift file:\n\"\"\"\nstruct Model {}\n\"\"\"\nThen the file is generated: No",
            message: "yes or no, not \"No\""
        ),
        Case(
            testDescription: "asking about a file before there is one",
            steps: "Then the file is generated: no",
            message: "There is no Swift file yet"
        ),
        Case(
            testDescription: "clones asked for before a scan",
            steps: twoCopies + "Then no clones are reported",
            message: "Nothing was scanned yet"
        ),
        Case(
            testDescription: "a scan with nothing left to scan",
            steps: twoCopies + "When the project is scanned with the options \"--exclude *.swift\"",
            message: "no .swift files found"
        ),
        Case(
            testDescription: "an option the command line doesn't have",
            steps: twoCopies + "When the project is scanned with the options \"--type4\"",
            message: "--type4"
        ),
        Case(
            testDescription: "an option the scan would ignore",
            steps: twoCopies + "When the project is scanned with the options \"--cross-project\"",
            message: "and not --cross-project"
        ),
        Case(
            testDescription: "another path among the options",
            steps: twoCopies + "When the project is scanned with the options \"Sources\"",
            message: "takes no other path"
        ),
        Case(
            testDescription: "clones asked for after a change, with no scan since",
            steps: twoCopies + "And the project's clones are recorded as the baseline\n"
                + "When \"A.swift\" is renamed to \"C.swift\"\nThen no clones are reported",
            message: "Nothing was scanned yet"
        ),
        Case(
            testDescription: "changing a file that isn't there",
            steps: twoCopies + "When \"C.swift\" is changed to:\n\"\"\"\nstruct Model {}\n\"\"\"",
            message: "no file \"C.swift\""
        ),
        Case(
            testDescription: "renaming a file that isn't there",
            steps: twoCopies + "When \"C.swift\" is renamed to \"D.swift\"",
            message: "no file \"C.swift\""
        ),
        Case(
            testDescription: "a baseline of no clones",
            steps: "Given the Swift files:\n  | A.swift |\nAnd the project's clones are recorded as the baseline",
            message: "no clones to record"
        ),
        Case(
            testDescription: "a scan against a baseline that wasn't recorded",
            steps: twoCopies + "When the project is scanned against the baseline",
            message: "There is no baseline yet"
        ),
        Case(
            testDescription: "suppressed clones of a scan without a baseline",
            steps: twoCopies + "And the project's clones are recorded as the baseline\n"
                + "When the project is scanned\nThen the number of clones the baseline suppresses is 0",
            message: "wasn't against the baseline"
        ),
        Case(
            testDescription: "a clone table with a column missing",
            steps: "Given the baseline records the clone:\n  | instances | mass |\n  | A.swift:1-5 | 100 |",
            message: "The table's columns are instances, mass, code, similarity"
        ),
        Case(
            testDescription: "a clone table with no clones",
            steps: recorded + "Then the baseline knows these clones:\n"
                + "  | instances | mass | code | similarity | known |",
            message: "no clones, only a header"
        ),
        Case(
            testDescription: "a similarity written as a percentage",
            steps: "Given the baseline records the clone:\n  | instances | mass | code | similarity |\n"
                + "  | A.swift:1-5, B.swift:1-5 | 100 | sum | 87% |",
            message: "between 0 and 1"
        ),
        Case(
            testDescription: "code for some of the copies",
            steps: "Given the baseline records the clone:\n  | instances | mass | code | similarity |\n"
                + "  | A.swift:1-5, B.swift:1-5, C.swift:1-5 | 100 | sum, product | 0.9 |",
            message: "one name, or one for each copy"
        ),
        Case(
            testDescription: "a place with no lines",
            steps: "Given the baseline records the clone:\n  | instances | mass | code | similarity |\n"
                + "  | A.swift, B.swift | 100 | sum | |",
            message: "is written \"A.swift:1-7\", not \"A.swift\""
        ),
    ]

    private static let stepsFile = FeatureFiles.shared.directory
        .deletingLastPathComponent()
        .appendingPathComponent("STEPS.md")

    @Test("the last step fails, and says why", arguments: falseClaims + misuses + reportCases + terminalCases)
    func theLastStepFails(_ glue: Case) async throws {
        let source = "Feature: F\nScenario: S\n" + glue.steps
        let pickle = try #require(PickleCompiler.compile(GherkinParser.parse(source, uri: "glue.feature")).first)
        let result = await ScenarioRunner(registry: try CloneSteps.registry()) { CloneWorld() }.run(pickle)

        let failure = try #require(result.failure, "Every step passed.")
        #expect(failure.step == pickle.steps.last)
        guard case let .failed(message) = failure.status else {
            Issue.record("The step didn't fail, but is \(failure.status).")
            return
        }
        #expect(message.contains(glue.message), "\(message)")
    }

    /// STEPS.md is what a writer of features reads, so it has to list every phrase
    /// there is, and none that there isn't.
    @Test("STEPS.md lists exactly the phrases that are defined")
    func stepsFileListsThePhrases() throws {
        let listed = try String(contentsOf: Self.stepsFile, encoding: .utf8)
            .split(separator: "\n")
            .compactMap { $0.firstMatch(of: /^\| `(?:Given|When|Then) ([^`]+)`/)?.1 }
            .map(String.init)
        let defined = try CloneSteps.registry().definitions.map(\.expression.source)
        #expect(listed.sorted() == defined.sorted())
    }

    @Test("a feature uses every phrase there is")
    func everyPhraseIsUsed() throws {
        let steps = FeatureFiles.shared.scenarios.flatMap(\.pickle.steps)
        let unused = try CloneSteps.registry().definitions
            .map(\.expression)
            .filter { phrase in steps.allSatisfy { phrase.match($0.text) == nil } }
        #expect(unused.map(\.source).isEmpty)
    }
}
