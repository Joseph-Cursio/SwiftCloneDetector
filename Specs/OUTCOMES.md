# Desired outcomes

What people should be able to do with swift-clone-detector, the features that serve each outcome, and what is missing. **Six of the ten outcomes have features, and four have none:** keeping a copy on purpose, seeing whether duplication is going down, being quick enough to run on every change, and getting started. The tool took under 10 seconds on two projects of up to 1,000 files, but the README doesn't say how to install it. To choose what to do, start with [what to work on next](#what-to-work-on-next).

swift-clone-detector is for Swift developers and teams who want to find copied code in their projects and stop more of it from getting in. Its library, `SwiftCloneDetectorKit`, is for people who build tools on it, and this page leaves them out.

A **clone** is a piece of code with all of its copies. There are three searches, called **passes**, and each finds what the others can't:

- the **default pass** finds exact and renamed copies;
- `--sequence` finds a copied run of statements or members;
- `--type3` finds **near copies**, which have changed since they were copied.

`--all` runs all three. A **baseline** is a file of the clones you have accepted, so that a run reports only new ones.

A *feature* here is a file of *scenarios*, examples that [run as tests](README.md#reading-a-feature). Each is listed once, under the outcome it mainly serves. Passing scenarios show that the tool does what its specs say, not that an outcome is met. So each outcome ends with a *met when*: how you could tell, and the evidence so far. Before that comes what falls short:

- A **gap** is something the docs promise that no scenario shows. It may work, and may have unit tests.
- A **mismatch** is something the docs say that isn't so.
- **Not met** is where the tool does what its docs say, and that isn't enough.
- An **open question** is one that nobody has decided yet.

**How far to trust this page.** The gaps were found on 29 December 2026 by reading the docs, the features, the code and the open issues, and by trying the commands. The times were measured that day on one Mac, an M5 Pro. Only what matters most to a user is here. For the rest, see the [open issues](https://github.com/Joseph-Cursio/SwiftCloneDetector/issues).

## What to work on next

The most serious first, as judged from this page on 29 December 2026. The order is a suggestion. One more silent problem is left out, because fewer people will meet it: a library named with `--shared` isn't checked unless `--cross-project` is there too ([outcome 8](#8-i-can-see-which-code-my-apps-should-share-through-a-library)).

1. **A check can pass without looking at all your files.** If a folder is renamed, or its name is mistyped in a CI job, the tool skips it and can still say that there are no clones. A file that isn't UTF-8 text is skipped the same way. Nobody is told. *Decision first:* should a missing folder, or a file that can't be read, stop the run or only give a warning? *Then a fix, small: one part of the code finds and reads the files for every kind of run.* [Issue 45](https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/45) and [issue 46](https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/46), [outcome 3](#3-i-know-which-of-my-files-were-checked-and-none-is-missed-without-my-knowing).
2. **Someone new isn't told how to install it.** The README's main commands work only inside a copy of this repo, and it doesn't say to make one. *Docs, small: one section on getting a copy, building it with `-c release` and running it on your own project, which already works.* Whether to publish releases as well can be decided later. No issue yet, [outcome 10](#10-i-can-get-from-the-readme-to-a-first-report-on-my-own-project).
3. **Nobody has checked that GitHub shows a new copy on a pull request.** The README says that it does. GitHub's docs suggest that it often won't, so a team that relies on it could miss new copies. *Try it first, on a test repo. Then a change to the README, or a fix, medium: the report for GitHub would need an entry for each copy, and its scenarios would change too.* [Issue 58](https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/58), [outcome 4](#4-the-report-tells-me-what-was-copied-where-and-how-sure-the-tool-is).
4. **Tidying up can fail the build.** A team that uses a baseline gets a "new" clone when someone renames a file that holds one of the copies, or removes one copy of three. The way out is to write the baseline again, and that also accepts any copy that really is new. *Decision first:* should a clone stay known after both of these changes? *Then a fix, medium: what the baseline file holds and how clones are compared with it would both change, and every team would have to write its baseline again.* No issue yet, [outcome 5](#5-my-build-fails-for-new-duplication-and-not-for-what-was-already-there).
5. **A run with no options can find nothing when there are near copies.** It says "No Type-1/2 clones found", which leaves out copies that were changed later. Someone new may take that as the whole answer, because the report doesn't mention `--all`. *Fix, small: one more line in the text report, which is put together in one place. The scenarios and tests that quote the report change with it.* No issue yet, [outcome 1](#1-i-find-code-that-was-copied-even-if-it-was-renamed-or-changed-afterwards).

## 1. I find code that was copied, even if it was renamed or changed afterwards

- **Features:** [renaming](Features/exact/renaming.feature), [similarity](Features/near-miss/similarity.feature) and [runs](Features/sequence/runs.feature).
- **Not met:** a run with no options finds only exact and renamed copies. It can say "No Type-1/2 clones found", and pass, when there is a near copy. Nothing in its report says that `--all` would look for more.
- **Mismatch:** the README says that the merged run [reaches full recall](../README.md#the-passes-compose) on the hand-judged cases, which means that it finds every real copy. The measured result is [14 of 15](../docs/pmd-comparison.md#type-3-scored-against-cases-read-by-hand). That was before December's changes to the searches, and the docs give no later result.
- **Open questions:**
  - Should a copy in which [two names have changed places](https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/52) be reported? Today no pass reports the whole copy if the names are also used elsewhere in it, and a swap like that is likely to be a bug.
  - Should a near copy be reported when its match is [also near to something larger](https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/50)? Today scanning more files can make it disappear.
- **Met when:** most of the copies that a careful reader finds are in the report. Measured only on the [32 hand-judged cases](../Evaluation/README.md), 15 of them real copies. All but two of the cases were found with this tool, so they show little of what it misses.

## 2. What it reports is real duplication that is worth my time

- **Features:** [thresholds](Features/exact/thresholds.feature) and [shared_names](Features/near-miss/shared_names.feature).
- **Not met:**
  - The default settings report a lot. On two projects of up to 1,000 files, the default pass listed 300 clones in one and 1,182 in the other. The largest come first, but nothing says which are most worth removing. With `--min-mass 60`, as in some of the README's examples, there were 94 and 556.
  - `--all` can list the same copied code twice, once for each pass that finds it. On this repo's own `Sources`, 21 of its 97 clones are wholly inside another one in the list.
- **Open question:** should a method be reported as a [near copy of an initializer](https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/51), or a function as one of a struct?
- **Met when:** most of the clones in a report on a real project are worth removing. Not measured. The nearest evidence is the hand-judged cases, where `--all` [is right about 29 of 32](../Evaluation/README.md#what-the-set-is-and-is-not). Two of its settings were tuned on some or all of those same cases, so expect less on other code. This was also measured before December's changes to the searches.

## 3. I know which of my files were checked, and none is missed without my knowing

- **Features:** [paths](Features/discovery/paths.feature), [exclude_globs](Features/discovery/exclude_globs.feature) and [generated_files](Features/discovery/generated_files.feature).
- **Not met:** no report names the files it checked or skipped. The text report counts both the files checked and the generated files skipped, `json` counts only the files checked, and `sarif` counts neither. None of them mentions files left out by `--exclude`.
- **Open questions:**
  - Should [a path that doesn't exist](https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/45) stop the run? Today it is ignored if another path has Swift files, so a typo in a CI job means that less is checked, and the job can still pass.
  - Should the report say that [a file isn't UTF-8](https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/46)? Today the file is skipped without a word.
- **Met when:** a file that should have been checked and wasn't is always named in the output. Not met: a path that doesn't exist and a file that isn't UTF-8 are both left out without a word.

## 4. The report tells me what was copied, where, and how sure the tool is

- **Features:** [combining](Features/passes/combining.feature) and [formats](Features/reports/formats.feature).
- **Mismatches:**
  - The README says that the `sarif` report makes clones show up [on a pull request](../README.md#output-formats) in GitHub. By GitHub's own docs, it [marks only the first copy](https://docs.github.com/en/code-security/reference/code-scanning/sarif-files/sarif-support-for-code-scanning) of each clone, and only if the pull request changes those lines. The copies are mostly listed by path, so when new code copies old code, the mark can be on the old code and not show. [This hasn't been tried on GitHub](https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/58).
  - The README says that GitHub can [track a clone across runs](../README.md#output-formats) by the fingerprint in the `sarif` report. By the same GitHub page, it uses only a fingerprint named `primaryLocationLineHash`, and the report's has another name. GitHub's upload action adds that one to a report with no fingerprints, but the page doesn't say what it does with one that has others. [This hasn't been tried either](https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/58).
- **Not met:** the report gives files, line numbers and a size, but no name and no code, so you have to open the files to see what was copied. It doesn't say whether a copy is exact or renamed: `--all` calls both `exact`.
- **Open questions:**
  - Should code that [two different clones share](https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/48) be reported too? If each clone has two copies, that code is in four places, and today nothing says so.
  - Should a copy written on [a single line](https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/47) be listed with the longer ones? Today it is left out without a word, unless you pass `--min-lines 1`, so you could change every copy listed and miss one.
- **Met when:** someone can go from the report to every copy, and decide what to do, without searching for more. Not measured.

## 5. My build fails for new duplication, and not for what was already there

- **Features:** [fingerprint](Features/baseline/fingerprint.feature), [file](Features/baseline/file.feature) and [exit_codes](Features/command/exit_codes.feature).
- **Not met:** some changes make a known clone new, and so fail the build, though nobody has made another copy: [renaming a file](Features/baseline/fingerprint.feature) that has a copy, adding the same line to every copy, or removing one copy of three. You then have to write the baseline again, which accepts every clone there is at that moment.
- **Open questions:**
  - Should a file that has nothing to do with a near copy be able to [make it new](https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/56)? With `--type3` or `--all` it still can, by changing which copies are similar enough to be reported together.
  - Should a run say which clones in the baseline [are gone](https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/57)? Today they stay in it without a word. If somebody copies the same code back to the same files, the build passes.
- **Gap:** [the same output every time](../README.md#output-formats) the same command is run. A [script](../Scripts/check-reproducibility.sh) checks it.
- **Met when:** a team keeps the check on for some months, and it fails only for copies that somebody added. Not measured.

## 6. I can keep a copy on purpose, and not be asked about it again

- **Features:** none. A baseline comes nearest, and its features are under outcome 5.
- **Not met:**
  - No option accepts one clone by itself. [`--write-baseline`](../README.md#baseline-mode-ci-ratchet) accepts every clone there is, wanted or not. You can copy one clone's entry into the baseline by hand, but the docs don't say so.
  - There is no place meant for the reason a copy is kept, in the code or in the baseline. One added to the baseline by hand is lost when the file is written again.
  - An accepted clone is asked about again after the changes listed under outcome 5, even if its copies still match.
- **Met when:** someone can accept one clone and give the reason, and it isn't reported again while its copies stay the same as each other. Not met.

## 7. I can see whether duplication is going down

- **Features:** none.
- **Not met:**
  - The text and `json` reports give the number of clones and of duplicated lines, but nothing says whether they went up or down since an earlier run. You have to keep the numbers yourself, such as from the [`json` report](../README.md#output-formats). Take them from a run without `--baseline`, which leaves the accepted clones out.
  - The number of duplicated lines isn't given as a share of all the lines, so a higher number may mean only that the project is larger, with the same share of copies as before.
  - Lines that are in two of the clones listed count twice, most of all with `--all`. On this repo's own `Sources`, `--all` reports 709 duplicated lines, and only 548 of them are different lines.
- **Met when:** someone can say, for a project they work on, whether it has more or less duplication than some months ago. Not measured.

## 8. I can see which code my apps should share through a library

- **Features:** [projects](Features/cross-project/projects.feature).
- **Open questions:**
  - Should [`--shared` without `--cross-project`](https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/44) be an error? Today the library isn't checked, and nothing says so.
  - Should a clone that [only the shared libraries have](https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/43) be reported as if an app had copied it?
- **Met when:** code that the report says to share is moved to a library, and the apps use it. Not measured.

## 9. It is quick enough to run on every change, even in a large project

- **Features:** none.
- **Not met:** every run checks everything. There is no way to look only for copies of the code that a change touches.
- **Gap:** the README says that finding near copies is [fine for small and medium projects](../README.md#limitations-by-design) and slows down sharply in large ones. No scenario shows it, and the docs give no times.
- **Met when:** a run on a large project adds little to the time a build takes. Not measured against a build. The tool alone took under 10 seconds on two projects of up to 1,000 files, and `--all` may be too slow on something much larger:

  | Scanned | Files | Default pass | `--all` |
  |---|--:|--:|--:|
  | [Swift-TDR](https://github.com/Joseph-Cursio/Swift-TDR)'s `Sources` | 776 | 0.5 s | 3.3 s |
  | [SwiftLintRuleStudio](https://github.com/Joseph-Cursio/SwiftLintRuleStudio), tests included | 989 | 1.5 s | 8.9 s |
  | Several projects and their dependencies at once | 6,738 | 12 s | 107 s, using 3.4 GB of memory |

  These are for a release build. The first two are the middle of three runs, and the last is one run.

## 10. I can get from the README to a first report on my own project

- **Features:** none.
- **Not met:**
  - The README doesn't say how to install the tool or add it to a project. Most of its examples use `swift run`, which as written works only in this repo's folder. Two call `swift-clone-detector` as if it were installed.
  - `swift run` makes a debug build, which took 3.4 seconds on Swift-TDR where a release build takes 0.5. The README doesn't mention `-c release`.
  - There are no releases to install or to pin a CI job to, though `--version` says 0.1.0.
- **Met when:** someone new gets from the README to a report on their own code without help. Not measured.
