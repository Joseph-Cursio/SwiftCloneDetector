# Step vocabulary

The phrases the feature files in `Features/` may use, what each one means to a reader, and what its step definition does. Keep the list small: a new phrase belongs here only when no existing one can say it. Steps describe what a user of the tool sees (the files, the options, and what is reported), never how the tool is built.

The step definitions are in `SwiftCloneDetectorSpecs/CloneSteps.swift` and `CloneSteps+Terminal.swift`, exactly the phrases below, what they read back from a JSON or SARIF report is in `ReportedClones.swift` and `JSONValues.swift`, running the built tool is in `Terminal.swift`, and the state a scenario builds up is in `SwiftCloneDetectorSpecs/CloneWorld.swift`. `SwiftCloneDetectorSpecs/CloneStepsTests.swift` runs each Then against a scenario that says something false, so a check that stopped checking would fail there. It also fails if this file and the step definitions list different phrases, or if no feature uses one. Each scenario gets a world and a temporary folder of its own, so scenarios run in parallel.

A phrase is literal text with four parameters: `{int}`, `{float}`, `{word}` (anything up to whitespace) and `{string}` (in double or single quotes, which the value leaves out). That is SwiftGherkin's subset of Cucumber Expressions: `(s)` and `/` are literal, not optional text or alternatives, and `\{` stands for a brace. A phrase matches a step's whole text, whatever its keyword. A step two phrases match fails as ambiguous.

## Given

Swift code that doesn't parse fails the step, as the parser would repair it and the scenario would be about the repaired code. Paths are relative to the scenario's project.

| Phrase | Means | Step definition |
|---|---|---|
| `Given the Swift file:` and a doc string | The one file the scenario is about. | Keeps the text. |
| `Given the Swift file, with CRLF line endings:` and a doc string | The same, as an editor on Windows would save it. | Keeps the text, each newline made CR LF. |
| `Given a Swift file with {string} on line {int} of its header comment` | The same, for a file that is long and otherwise empty: `//` lines, then the text as a comment on that line, then `struct Model {}`. | Builds and keeps the text. |
| `Given the Swift file {string}:` and a doc string | A file of the project, by its path. | Writes it. |
| `Given the Swift file {string}, saved as Latin-1:` and a doc string | A file of the project that isn't UTF-8. It needs a character such as é, or it would be both. | Writes it in Latin-1. |
| `Given the Swift files:` and a table of one column, with no header | Files of the project, by their paths, where what is in them doesn't matter. | Writes each, holding an empty struct. |
| `Given the project's clones are recorded as the baseline` | What `--write-baseline` does with the project as it is now and the default options. A project with no clones fails the step. | Scans as `When the project is scanned` does, and makes a `Baseline` of the clones. |
| `Given the project's clones are recorded as the baseline with the options {string}` | The same with these options, which are read as in `the project is scanned with the options {string}`. | The same. |
| `Given the baseline records the clone:` and a table with the columns `instances`, `mass`, `code` and `similarity` | A baseline that has this clone. The fingerprint is made of the mass, the code and the file of each copy. The line numbers and the similarity are there to show that they don't count. | A `Baseline` of a `CloneClass` for each row. |
| `Given the baseline file {string}:` and a doc string | A baseline file as it is given, for one the tool refuses. Its name ends in `.json`. | Writes it. |

## When

There are two ways to run the tool. **Most scenarios scan**, and look at the clones found. **A scenario about what is printed, the exit code or a baseline file runs the tool in a terminal**, as a program of its own.

A scan makes the calls `CloneDetectorCommand.run()` makes up to the report, in the test's process: it parses the options, loads the files, leaves out the generated ones, finds the clones, keeps those that span projects under `--cross-project`, and compares them with the baseline. It doesn't call `run()`, which prints. A scan with no files left to read fails the step, as it is a usage error for the tool. Changing a file forgets the last scan and the last run, so a Then always needs one after the change. A scan also forgets the last run, and a run the last scan.

| Phrase | Means | Step definition |
|---|---|---|
| `When {string} is changed to:` and a doc string | A file the project has gets new text. | Writes it. |
| `When {string} is renamed to {string}` | A file the project has gets a new path. | Moves it. |
| `When the file {string} is deleted` | A file the project has is gone. | Removes it. |
| `When the project is scanned` | `swift-clone-detector` with the project's folder and no options. | Scans the project's folder. |
| `When the project is scanned with the options {string}` | The same with these options. They are split at spaces with no shell, so a glob needs no quotes. Another path, `--cross-project`, `--shared`, `--baseline` and `--write-baseline` fail the step: the first three are for `the command {string} is run`, and the other two for `{string} is run in a terminal`. | Parses the options, then scans. |
| `When the path {string} is scanned` | `swift-clone-detector` with a file or folder of the project, and no options. | Scans that path. |
| `When the command {string} is run` | The whole command line, such as `swift-clone-detector --cross-project App1 App2`, in the project's folder. For what the phrases above can't say: several paths, a path that isn't there, `--cross-project` and `--shared`. It is split at spaces with no shell. A path outside the project, `--exclude`, `--baseline` and `--write-baseline` fail the step. | Parses the arguments, then scans the paths they name. |
| `When the project is scanned against the baseline` | `--baseline`, with the baseline a Given step recorded and no other options. | Scans, and splits the clones with `Baseline.partition(_:)`. |
| `When the project is scanned against the baseline with the options {string}` | The same with these options, which are read as in `the project is scanned with the options {string}`. | The same. |
| `When {string} is run in a terminal` | The whole command line, such as `swift-clone-detector --format json Sources`, in the project's folder, with any option. It is split at spaces with no shell. A path that leads out of the project fails the step. | Starts the tool that was built with the tests, and waits for it to end. |

## Then

A clone is written as the places its copies are at, such as `A.swift:1-7, B.swift:1-7`: each one's file, first line and last line, in the order of their paths.

| Phrase | Means | Step definition |
|---|---|---|
| `Then the file is generated: {word}` | `yes` if the file has a generator's marker, so that a scan would leave it out, or `no`. | `GeneratedSource.isGenerated(_:)` of the one file. |
| `Then the glob {string} excludes {string}: {word}` | `yes` if `--exclude` with this glob drops a file a run finds at this path, or `no`. Needs no file. | `isExcluded(_:patterns:)`. |
| `Then the files scanned are:` and a table of one column, with no header | Every file the scan read, in the order of their paths. One more or fewer fails. | The files left after `--exclude`, build directories and generated files. |
| `Then the clones reported are:` and a table of one column, with no header | Every clone the scan reports, the largest first. One more or fewer fails. | The clones found, without those the baseline has. |
| `Then no clones are reported` | The scan reports none. | The same, empty. |
| `Then the cross-project clones reported are:` and a table with the columns `group`, `projects` and `instances` | Every clone a `--cross-project` scan reports, the largest first. The group is `hoist candidate` or `duplicated from shared`, and the projects are written as the report does, `App1 + App2`. | What `CrossProjectAnalyzer` keeps of the clones found. |
| `Then the passes that found the clones are:` and a table with the columns `pass` and `instances` | Every clone the scan reports, the largest first, and the pass the reports name for it when several ran: `exact`, `sequence` or `near-miss`. | The label of each clone's `pass`. |
| `Then the JSON report's clones are:` and a table with the columns `pass` and `instances` | Every clone `--format json` prints, and its `pass`. | Reads the text of `jsonReport`. |
| `Then the SARIF report's clones are:` and a table with the columns `rule` and `instances` | Every clone `--format sarif` prints, and the rule it is filed under. | Reads the text of `sarifReport`. |
| `Then the number of clones the baseline suppresses is {int}` | How many clones were found but left out of the report, as the baseline has them. | The clones `Baseline.partition(_:)` calls known. |
| `Then the baseline knows these clones:` and a table with the columns `instances`, `mass`, `code`, `similarity` and `known` | For each row, `yes` if a run that found this clone would leave it out of the report, or `no`. | `Baseline.partition(_:)` of a `CloneClass` for the row. |
| `Then the exit code is {int}` | How the last run in a terminal exited. | The process's exit code. |
| `Then it prints:` and a doc string | All that the last run in a terminal printed on standard output, but for the newline at its end. Errors aren't part of it. | Compares the whole text. |
| `Then the error is {string}` | The first line of the last run's errors, without the `Error: ` it starts with. How to use the tool comes after it. | Reads standard error. |
| `Then the JSON it prints holds:` and a table with the columns `key` and `value` | Values in the JSON or SARIF that the last run printed. Anything but JSON there fails, and a key the table leaves out isn't checked. | Reads all of standard output. |
| `Then the baseline file {string} holds:` and a table with the columns `key` and `value` | Values in a baseline file that the tool wrote. | Reads the file. |

A **key** is the way to one value: names, and places in a list counted from 0, such as `clones.0.mass`. The value of a list is its length, as `2 items`.

In a table of clones, **instances** is the places, **mass** the size in syntax nodes, **code** a made-up name for the code of each copy, or one name if it is the same, and **similarity** a near-miss clone's, from 0 to 1, or empty for an exact clone.

## Tags

| Tag | Means |
|---|---|
| `@undecided` | The scenario states what happens today, which may not be what should happen. Its comment says what the question is. It runs like any other scenario, and its test case's name ends in `[@undecided]`. |
| `@wip` | The scenario isn't expected to pass yet. Its failure is recorded as a known issue, and once it passes the test fails at the scenario's line, saying to take the tag off. |
