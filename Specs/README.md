# Specs: living documentation

What swift-clone-detector reports, written as Gherkin scenarios that run as tests, so the documentation can't quietly become wrong. Most scenarios give some Swift files and say exactly which are scanned, or which clones are reported. Some run the built tool and say what it prints and how it exits. The others check one rule by itself, such as whether a glob matches a path.

**Status: executed by `swift test`.** Every scenario is a test case of the `SwiftCloneDetectorSpecs` target, and CI's "Build and test" job, which is started by hand, runs them with the unit tests. A file that doesn't parse fails the run, naming its file and line, rather than being left out.

## Running them

```
swift test --filter '^SwiftCloneDetectorSpecs\.'      # the scenarios, and the tests of their steps
```

Each scenario's test case is named by its file, line and name, such as `renaming.feature:12 A copy with other comments, indentation and blank lines is a Type-1 clone`; an outline's line is its example row's. A failure says which step failed and why, with the feature's rows beside the actual ones, and points at the step's line in the `.feature` file, so Xcode opens the feature there. A step no definition matches fails too, with the definition to write, and so does a scenario with no steps.

## Layout

```
Specs/
  README.md                  this file
  OUTCOMES.md                what users should be able to do, the features behind each outcome, and what is missing
  STEPS.md                   the step vocabulary: every phrase a feature may use, and what it does
  Features/
    discovery/               which files are scanned
    exact/                   the Type-1/2 pass
    near-miss/               the Type-3 pass
    sequence/                the --sequence pass
    passes/                  how the passes combine
    cross-project/           --cross-project mode
    baseline/                which clones a baseline has already, and its file
    reports/                 what the text, JSON and SARIF reports hold
    command/                 how the command exits
  SwiftCloneDetectorSpecs/   the test target: the step definitions, their own tests, and the tests that run every feature
```

[OUTCOMES.md](OUTCOMES.md) groups the features by what they let a user do, and says what is missing. `OutcomesPageTests` fails when the page leaves out a feature, or links to one that isn't there.

So far:

- [discovery/generated_files.feature](Features/discovery/generated_files.feature): which header comments mark a file as generated, and what `--include-generated` does.
- [discovery/exclude_globs.feature](Features/discovery/exclude_globs.feature): which paths an `--exclude` glob drops, and which build directories are skipped without one.
- [discovery/paths.feature](Features/discovery/paths.feature): which files the paths on the command line lead to.
- [exact/renaming.feature](Features/exact/renaming.feature): what a copy may change and still match, under `--type1` and `--type2`.
- [exact/thresholds.feature](Features/exact/thresholds.feature): how large a clone has to be, and when one inside another is reported.
- [near-miss/similarity.feature](Features/near-miss/similarity.feature): what `--type3` calls a near copy, and what `--similarity` changes.
- [near-miss/shared_names.feature](Features/near-miss/shared_names.feature): which pairs of one shape `--min-identifier-overlap` and `--min-distinctiveness` leave out.
- [sequence/runs.feature](Features/sequence/runs.feature): which runs of statements or members `--sequence` finds.
- [passes/combining.feature](Features/passes/combining.feature): which passes the options run, and how their clones make one report.
- [cross-project/projects.feature](Features/cross-project/projects.feature): which clones `--cross-project` reports, and in which group.
- [baseline/fingerprint.feature](Features/baseline/fingerprint.feature): which changes keep a clone known to a baseline, and which make it new.
- [baseline/file.feature](Features/baseline/file.feature): what `--write-baseline` writes, and what `--baseline` does with the file, or with one it can't use.
- [reports/formats.feature](Features/reports/formats.feature): what the text, JSON and SARIF reports say.
- [command/exit_codes.feature](Features/command/exit_codes.feature): when the command exits with 0, 2 and 64.

The parser and runner are [SwiftGherkin](https://github.com/Joseph-Cursio/SwiftGherkin)'s, not Cucumber's: a package with no dependencies of its own, which only the `SwiftCloneDetectorSpecs` target uses, so a package that depends on `SwiftCloneDetectorKit` never fetches it. It reads English keywords only, and its step phrases are a subset of Cucumber Expressions (STEPS.md says which). It is stricter than Cucumber about slips that would let a scenario pass having checked nothing: a scenario with no steps fails, an outline needs at least one example row, and a line under a Scenario, Background or Examples that looks like a step or keyword written wrongly (`then` in lower case, `Scenario` without its colon) is a parse error, not description.

## Reading a feature

- A `Rule:` groups the scenarios that show one rule.
- A comment above a scenario explains a surprise, such as where the README says otherwise. Not every rule here is in the README.
- `@undecided` marks a scenario that states what happens today, which may not be what should happen. Its comment says what the question is. It runs like any other.
- `@wip` marks a scenario that isn't expected to pass yet. Its failure is recorded as a known issue, and once it passes the test fails at the scenario's line, saying to take the tag off.

These features say what the rules are, by example. How good the rules are, on real code judged by hand, is for [Evaluation](../Evaluation/README.md).
