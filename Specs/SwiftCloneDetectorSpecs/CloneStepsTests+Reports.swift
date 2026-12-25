//
//  CloneStepsTests+Reports.swift
//  SwiftCloneDetectorSpecs
//
//  The failing scenarios for a whole command line, and for what a report says
//  about each clone beyond where it is.
//

extension CloneStepsTests {
    /// Two projects that hold one clone.
    private static let twoProjects = twoCopies
        .replacing("\"A.swift\"", with: "\"App1/A.swift\"")
        .replacing("\"B.swift\"", with: "\"App2/B.swift\"")

    private static let compared = twoProjects
        + "When the command \"swift-clone-detector --cross-project App1 App2\" is run\n"

    static let reportCases: [Case] = [
        Case(
            testDescription: "the wrong group",
            steps: compared + "Then the cross-project clones reported are:\n  | group | projects | instances |\n"
                + "  | duplicated from shared | App1 + App2 | App1/A.swift:1-4, App2/B.swift:1-4 |",
            message: "+ | hoist candidate        | App1 + App2 | App1/A.swift:1-4, App2/B.swift:1-4 |"
        ),
        Case(
            testDescription: "a project left out",
            steps: compared + "Then the cross-project clones reported are:\n  | group | projects | instances |\n"
                + "  | hoist candidate | App1 | App1/A.swift:1-4, App2/B.swift:1-4 |",
            message: "+ | hoist candidate | App1 + App2 | App1/A.swift:1-4, App2/B.swift:1-4 |"
        ),
        Case(
            testDescription: "the wrong pass",
            steps: twoCopies + "When the project is scanned\nThen the passes that found the clones are:\n"
                + "  | pass | instances |\n  | sequence | A.swift:1-4, B.swift:1-4 |",
            message: "+ | exact    | A.swift:1-4, B.swift:1-4 |"
        ),
        Case(
            testDescription: "the wrong pass in the JSON report",
            steps: twoCopies + "When the project is scanned\nThen the JSON report's clones are:\n"
                + "  | pass | instances |\n  | sequence | A.swift:1-4, B.swift:1-4 |",
            message: "+ | exact    | A.swift:1-4, B.swift:1-4 |"
        ),
        Case(
            testDescription: "the wrong SARIF rule",
            steps: twoCopies + "When the project is scanned\nThen the SARIF report's clones are:\n"
                + "  | rule | instances |\n  | type3-near-miss-clone | A.swift:1-4, B.swift:1-4 |",
            message: "+ | type1-2-clone         | A.swift:1-4, B.swift:1-4 |"
        ),
        Case(
            testDescription: "a report table with other columns",
            steps: twoCopies + "When the project is scanned\nThen the passes that found the clones are:\n"
                + "  | instances |\n  | A.swift:1-4, B.swift:1-4 |",
            message: "The table's columns are pass, instances"
        ),
        Case(
            testDescription: "groups asked for without --cross-project",
            steps: twoCopies + "When the project is scanned\nThen the cross-project clones reported are:\n"
                + "  | group | projects | instances |",
            message: "without --cross-project"
        ),
        Case(
            testDescription: "the SARIF report of a cross-project run",
            steps: compared + "Then the SARIF report's clones are:\n  | rule | instances |",
            message: "a run without --cross-project"
        ),
        Case(
            testDescription: "a command line for another tool",
            steps: twoCopies + "When the command \"swift --type2 .\" is run",
            message: "starts with swift-clone-detector"
        ),
        Case(
            testDescription: "a command line with a baseline",
            steps: twoCopies + "When the command \"swift-clone-detector --baseline known.json .\" is run",
            message: "doesn't take --exclude, --baseline"
        ),
        Case(
            testDescription: "a path outside the project",
            steps: twoCopies + "When the command \"swift-clone-detector ../Other\" is run",
            message: "in the project's folder"
        ),
        Case(
            testDescription: "one project to compare",
            steps: twoProjects + "When the command \"swift-clone-detector --cross-project App1\" is run",
            message: "at least two project roots"
        ),
        Case(
            testDescription: "a Latin-1 file that is UTF-8 too",
            steps: "Given the Swift file \"A.swift\", saved as Latin-1:\n\"\"\"\nstruct Model {}\n\"\"\"",
            message: "the same in Latin-1 and UTF-8"
        ),
    ]
}
