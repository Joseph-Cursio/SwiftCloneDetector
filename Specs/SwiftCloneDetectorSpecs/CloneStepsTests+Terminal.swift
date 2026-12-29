//
//  CloneStepsTests+Terminal.swift
//  SwiftCloneDetectorSpecs
//
//  The failing scenarios for the tool run as a program of its own.
//

extension CloneStepsTests {
    private static let ran = twoCopies + "When \"swift-clone-detector .\" is run in a terminal\n"
    private static let printedJSON = twoCopies
        + "When \"swift-clone-detector --format json .\" is run in a terminal\nThen the JSON it prints holds:\n"
    private static let refused = twoCopies + "When \"swift-clone-detector Nowhere\" is run in a terminal\n"
    private static let recordedFile = twoCopies
        + "When \"swift-clone-detector --write-baseline known.json .\" is run in a terminal\n"

    static let terminalCases: [Case] = falseTerminalClaims + terminalMisuses

    private static let falseTerminalClaims: [Case] = [
        Case(
            testDescription: "the wrong exit code",
            steps: ran + "Then the exit code is 0",
            message: "actual:   2"
        ),
        Case(
            testDescription: "less than all that is printed",
            steps: ran + "Then it prints:\n\"\"\"\nFound 1 Type-1/2 clone class(es) across 2 file(s); "
                + "~4 duplicated line(s).\n\"\"\"",
            message: "Clone #1"
        ),
        Case(
            testDescription: "another error",
            steps: refused + "Then the error is \"no such folder\"",
            message: "Error: no .swift files found"
        ),
        Case(
            testDescription: "an error where there is none",
            steps: ran + "Then the error is \"no .swift files found\"",
            message: "The first line of the errors"
        ),
        Case(
            testDescription: "the wrong value in the JSON",
            steps: printedJSON + "  | key | value |\n  | cloneCount | 2 |",
            message: "+ | cloneCount | 1     |"
        ),
        Case(
            testDescription: "the wrong length of a list",
            steps: printedJSON + "  | key | value |\n  | clones.0.instances | 3 items |",
            message: "+ | clones.0.instances | 2 items |"
        ),
        Case(
            testDescription: "the wrong value in a baseline file",
            steps: recordedFile + "Then the baseline file \"known.json\" holds:\n  | key | value |\n  | version | 1 |",
            message: "+ | version | 2     |"
        ),
    ]

    private static let terminalMisuses: [Case] = [
        Case(
            testDescription: "a key the JSON doesn't have",
            steps: printedJSON + "  | key | value |\n  | clones.1.mass | 63 |",
            message: "there is no \"1\""
        ),
        Case(
            testDescription: "a key that holds other values",
            steps: printedJSON + "  | key | value |\n  | clones.0 | 63 |",
            message: "name one of them"
        ),
        Case(
            testDescription: "a table of values with other columns",
            steps: printedJSON + "  | name | value |\n  | cloneCount | 1 |",
            message: "The table's columns are key, value"
        ),
        Case(
            testDescription: "a table with no values",
            steps: printedJSON + "  | key | value |",
            message: "no values, only a header"
        ),
        Case(
            testDescription: "the text report read as JSON",
            steps: ran + "Then the JSON it prints holds:\n  | key | value |\n  | cloneCount | 1 |",
            message: "isn't JSON"
        ),
        Case(
            testDescription: "an exit code asked for after a scan, with no run since",
            steps: ran + "And the project is scanned\nThen the exit code is 2",
            message: "Nothing was run in a terminal yet"
        ),
        Case(
            testDescription: "an exit code asked for after a change, with no run since",
            steps: ran + "And the file \"B.swift\" is deleted\nThen the exit code is 2",
            message: "Nothing was run in a terminal yet"
        ),
        Case(
            testDescription: "clones asked for after a run, with no scan since",
            steps: twoCopies + "When the project is scanned\nAnd \"swift-clone-detector .\" is run in a terminal\n"
                + "Then no clones are reported",
            message: "Nothing was scanned yet"
        ),
        Case(
            testDescription: "a run with no files",
            steps: "When \"swift-clone-detector .\" is run in a terminal",
            message: "The project has no files yet"
        ),
        Case(
            testDescription: "another tool in the terminal",
            steps: twoCopies + "When \"rm A.swift\" is run in a terminal",
            message: "starts with swift-clone-detector"
        ),
        Case(
            testDescription: "a baseline written outside the project",
            steps: twoCopies + "When \"swift-clone-detector --write-baseline=/known.json .\" is run in a terminal",
            message: "in the project's folder"
        ),
        Case(
            testDescription: "deleting a file that isn't there",
            steps: twoCopies + "When the file \"C.swift\" is deleted",
            message: "no file \"C.swift\""
        ),
        Case(
            testDescription: "deleting a file outside the project",
            steps: twoCopies + "When the file \"../C.swift\" is deleted",
            message: "in the project's folder"
        ),
        Case(
            testDescription: "a baseline file with another ending",
            steps: "Given the baseline file \"known.swift\":\n\"\"\"\n{}\n\"\"\"",
            message: "is named .json"
        ),
    ]
}
