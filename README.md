# swift-clone-detector

[![Why this project](https://img.shields.io/badge/docs-why%20this%20project-blue)](docs/why-this-project.md)
[![vs PMD CPD](https://img.shields.io/badge/docs-vs%20PMD%20CPD-blue)](docs/pmd-comparison.md)

A Type-1/2/3 Swift clone detector built on SwiftSyntax. It finds the copy-paste
duplication that token-based tools (PMD/CPD) handle poorly on Swift, by matching
**AST structure** instead of token runs.

A head-to-head on three real, recently de-duplicated repos backs this up:
[**swift-clone-detector vs PMD CPD**](docs/pmd-comparison.md). In each, the
verbatim pass matches PMD's count while `--type2` adds the renamed clones CPD is
blind to — over files PMD sometimes can't even tokenize.

SwiftPM package; depends on swift-syntax (parsing) and swift-argument-parser
(the CLI).

## What it catches

| Clone type | Example | Caught |
|---|---|---|
| Type-1 (exact) | verbatim copy-paste | ✅ |
| Type-2 (renamed) | same code, `total` → `sum`, `42` → `99` | ✅ (default) |
| Type-3 (statements added/removed) | a copy with an extra `guard` | ✅ (`--type3`) |
| Type-4 (same behavior, different impl) | line-diff vs char-diff sharing one algorithm | ❌ — needs a reading pass |

## How it works

### Type-1/2 — exact structural match (`CloneFinder`)

1. **Parse** each file with `SwiftParser` → `SourceFileSyntax`.
2. **Walk** every subtree post-order, computing a stable FNV-1a hash over
   `(node.kind, children…)`. Leaf tokens are normalized per `Normalization`:
   identifiers/literals collapse to placeholders for Type-2, stay verbatim for
   Type-1. Only subtrees rooted at meaningful boundaries (`AnchorKinds`) and at
   or above `--min-mass` nodes are recorded.
3. **Bucket** fragments by hash, then **confirm** each bucket with a full
   structural signature (guards against hash collisions).
4. **Subsume** — report the largest clone in a nest and drop a sub-clone whose
   every copy is inside a larger reported clone, so a duplicated function is
   reported once, not once per nested loop. A sub-clone with a copy anywhere else
   is reported too, with all of its copies. A class is also dropped if another has all
   of its copies and more. When a function is copied both inside and outside types, the
   copies outside match each other twice, as functions and as statements of their files,
   and only the class with every copy is reported.

### Type-3 — near-miss clustering (`NearMissFinder`)

An exact hash shatters the moment a statement is inserted, so Type-3 uses a
Deckard-style **characteristic vector** instead:

1. Reduce each significant subtree to a multiset of node-kind counts — a
   fingerprint that only *shifts* when a few nodes are added or removed.
2. **Weight each kind by how rare it is** across this run's fragments,
   `1 + ln(N / df)`. Unweighted, a construct every fragment carries counts as
   much as one only a few do, and two SwiftUI bodies rendering entirely
   different things score alike because both are mostly `FunctionCallExpr` and
   `MemberAccessExpr`. `--uniform-weighting` restores the flat scoring.
3. **Skip fragments that carry no distinguishing structure** — those whose mean
   node-kind weight is below `--min-distinctiveness` (1.55). A fragment built only
   from constructs every other fragment also uses matches anything of its size,
   which is how four unrelated memberwise initialisers scored 90%. The floor is
   ignored when it could not mean anything: under `--uniform-weighting`, or in a
   scan of fewer than 30 fragments.
4. Cluster subtrees of the **same anchor kind** whose vectors score ≥
   `--similarity` (weighted Sørensen–Dice) via union-find. Any two members of types
   are one kind, and so are any two statements or top-level declarations, so a
   method can match an initializer. Every pair in a class has to reach the
   threshold and a fragment goes in one class, the largest placed first, so a near
   copy can go unreported when its match is also near to something larger. Two
   fragments with an identical signature don't make a pair — exact and renamed
   copies belong to the Type-1/2 pass — though both can be listed in a class that a
   third fragment brings them into. The signature treats all names as one, so a copy
   with two names swapped is left out here, while Type-2 rejects it as renamed
   inconsistently: neither pass reports it.
5. **Require shared naming** — two fragments must also have at least
   `--min-identifier-overlap` (0.25) of their distinct identifiers in common,
   weighted by how rare each name is across files. The vector is blind to names,
   so without this two unrelated models built from stored properties and a
   memberwise init score 90% alike; copy-paste keeps most of its names even when
   a few locals change. The check holds for every pair in a class, as the
   similarity threshold does.
6. **Keep code apart from the code around it** — a fragment's own parent is also a
   fragment, and where the parent adds only a wrapper (`while`, `do`, `Task { }`
   around one big statement) the two are similar enough to cluster together. Two
   fragments with code in common never share a class. Nor does a statement share one
   with a different construct that holds a copy of it: a `do` goes with the `do` in
   another function, not with that function. (An exact copy counts only if there is
   a near one too, as it makes no near-miss class by itself.) Type-1/2 needs no such
   step: a parent and child never share an exact signature.
7. Subsume nested clusters, same as above, and report each class with its
   minimum pairwise similarity.

### The passes compose

They look for different shapes and each is blind to the others', so naming more
than one now runs all of them and merges the results:

```sh
swift-clone-detector . --all              # every pass
swift-clone-detector . --type3 --sequence # or name the ones you want
```

Naming none still runs the subtree pass alone, and `--type3 --sequence` runs those
two without it. `--type1` wins over `--type2` and applies to `--sequence` too, but
not to `--type3`. A report of several passes labels each class with the pass that
found it, because "exact" and "87% similar" are different claims.

A class whose every copy is inside a larger reported one is dropped, but merging
never lets a weaker claim hide a stronger one — exact, then sequence, then
near-miss. So a near-miss class does not subsume an exact match it happens to
contain. A class with only some of the copies of another is dropped too, unless it
makes the stronger claim.

**No single pass finds everything.** Duplication spanning more than one
declaration — two classes sharing a run of stored properties and a method — is
invisible to `--type2` and `--type3` alike, because it is not one subtree.
Scored against hand-judged cases in [`Evaluation/`](Evaluation/README.md), only
the merged run reaches full recall.

## Usage

```sh
# Type-2 (default): exact + renamed
swift run swift-clone-detector --min-mass 60 /path/to/Sources

# Type-3: near-miss copies that drifted by a few statements
swift run swift-clone-detector --type3 --min-mass 90 --similarity 0.88 /path/to/Sources

# Sequence clones: a duplicated run of statements that isn't a whole subtree
swift run swift-clone-detector --sequence --min-mass 40 /path/to/Sources
```

`--sequence` catches a copy-pasted **run of two or more consecutive statements or
members** that the default pass misses because it spans a sub-list of a body, not a
single subtree (e.g. four statements lifted out of one function into the middle of
another). It hashes each statement and finds the longest runs, across every
statement/member list, that match under one renaming, as in the exact pass — so
these are reported as Type-1/2 clones (a sequence clone is an exact/renamed
duplication; only the *shape* it spans differs). A run ends where the renaming
does, so a statement next to a copy that only looks alike doesn't hide it.
`--min-mass` floors the run's total node count. A run of only `import` declarations
is not reported; one that goes on past them is, imports included.

Runs must also share naming, as near-miss fragments must: a list of one repeated
shape — enum cases, stored properties, `static let` constants — matches itself at
every offset under renaming, though each item names something different. Runs whose
identifiers overlap by less than `--min-identifier-overlap` are not reported as
copies of each other, but a shorter run inside them that shares enough is. The
subtree pass is not gated: matching renamed copies is what it is for.

`--min-mass` (default `20` syntax nodes) is the precision dial (higher = fewer,
larger clones). `--min-lines` (default `2`, `1` = off) drops code that spans fewer
lines, from its first line of code to its last. It is applied to each copy, so one
written on a single line is left out by default. Exit code is
`2` when clones are found (handy for CI gating), `0` when clean, and `64`
(`EX_USAGE`) on a usage error. Run `--help` for the full option list (the CLI is
built on swift-argument-parser, so `--help` and `--version` are generated).

`--min-distinct-identifiers N` is a second, orthogonal precision dial: it drops
fragments carrying fewer than `N` distinct identifier tokens. Where `--min-mass`
filters by *size*, this filters by *unique naming* — useful against
large-but-repetitive structure (a long `switch`, a chained builder) that clears
the size floor while being semantically thin. Off by default (`0`).

`--min-identifier-overlap F` (default `0.25`, `0` = off) is the shared-naming
gate on the near-miss and sequence passes described above. It is a weighted
Jaccard index over distinct identifiers: a name used in most files, such as
`String` or `id`, counts for little; one used in a handful counts for a lot. The
files being compared count too, so in a scan of just two files the names they share
count for less than the rest.

Paths may be files or folders, and default to the current folder. A folder is
searched at any depth for files ending in `.swift`, hidden folders included, and
all the paths are compared as one scan. A path that doesn't exist, or a file that
isn't UTF-8, is ignored without a warning, unless no file is left to scan. A file
that several paths lead to, or a symbolic link, is scanned once. It is named by its
own folder and not by a link to it, then by the deepest of the paths, then by the
first.

Build directories (`.build*`, `.swiftpm`, `DerivedData`, `.git`) are skipped
wherever they are under a path you give. The path itself is scanned even if it is a
build directory or is in one: `.build/checkouts` scans your dependencies.

Use `--exclude GLOB` (repeatable) to skip your own files — generated code, test
scaffolding, fixtures. A glob matches a file's full path or its bare
name, and `*` spans directory separators, so both `--exclude '*Tests.swift'` and
`--exclude '*/Generated/*'` work. A file with several names, through links or
overlapping paths, is skipped only if each of them matches. For example:

```sh
swift run swift-clone-detector --exclude '*Tests.swift' --exclude '*.pb.swift' Sources
```

Generated files are skipped too: those that say so in the comments above their
first line of code, within the first 40 lines, with a marker such as `DO NOT EDIT`
or `Generated by`. A comment that only mentions generated code, such as
`/// The totals generated by the server.`, doesn't count. In a documentation comment
on a declaration, `Generated by` counts only if it names the file:
`/// This file is generated by …`. Pass `--include-generated` to scan generated files.

### Output formats

`--format` selects how results are rendered (all formats share the same exit
codes):

| Format | Use |
|---|---|
| `text` (default) | human-readable console report |
| `json` | the detector's own compact schema, for scripting/dashboards |
| `sarif` | SARIF 2.1.0 — drops straight into GitHub code-scanning |

```sh
# Upload to GitHub code-scanning so clones surface as inline PR annotations.
swift run swift-clone-detector --format sarif Sources > clones.sarif
```

In a run of several passes, both say which one found each clone:

- **JSON:** each clone's `pass`, which is there for one pass too, is `exact`,
  `sequence` or `near-miss`. `exact` is the pass of `--type1` and `--type2`, so
  without `--type1` it includes renamed copies. The report's `mode` is `type1-2` or `type3` for a run of one pass, `combined` for several, and
  `cross-project` with `--cross-project`.
- **SARIF:** a near-miss clone is under the rule `type3-near-miss-clone`, and any
  other under `type1-2-clone`. With `--cross-project` the rule is the group instead.
  In a run of several passes, each message ends with the pass, such as `[sequence]`.

The same command over the same files gives the same output, byte for byte, in
whatever order the file system lists them: they are compared in the order of their
paths. Each clone carries a stable `fingerprint` (see below); SARIF mirrors it in
`partialFingerprints` so GitHub can track a clone across runs.

### Baseline mode (CI ratchet)

On a codebase that already has duplication, failing on *every* clone makes the
exit-`2` gate unadoptable. A baseline records the clones you've already accepted
so the gate fails only on clones that are **new** since it was written:

```sh
# 1. Record the current clones once, commit the file.
swift run swift-clone-detector --min-mass 60 --write-baseline clones-baseline.json Sources

# 2. In CI, fail only on clones absent from the baseline.
swift run swift-clone-detector --min-mass 60 --baseline clones-baseline.json Sources
```

A clone's baseline identity is its code, its mass and the file each copy is in. Its
absolute line numbers are deliberately left out. So is the similarity of a near-miss
clone, as adding or changing any other file can move it. In the code, the values of
numbers and strings don't count, and names only by which of them are the same. So a
recorded clone stays suppressed when it drifts up or down its files, and when
something in it is renamed, unless to a name it already uses. It resurfaces as new
when its code changes (`true` to `false`, or `1` to `1.5`, is a change), or when it
has a copy more or fewer, or one in another file.

With `--type3` or `--all`, adding or changing a file that has nothing to do with a
near-miss clone can still make a clone new. The similarity decides what is reported,
so a small change in it can bring two copies over the `--similarity` threshold, or
add a copy to a recorded clone or take one out of it.

Two clones can have the same identity, such as one copied again by other names with
`--type1`. If a run finds more of them than the baseline has, it reports them all,
as it can't tell which is new.

A baseline of version 1, written before the code was part of this, is refused, and so
is one of version 2, which had the similarity in it. Write it again with
`--write-baseline`. That accepts every clone there is now, so first check with the
version that wrote it that there are no new ones.

The baseline file is sorted by fingerprint and carries each clone's files/mass, so
its diffs are reviewable in a pull request. Generate and check the baseline with
the **same path arguments** so the recorded paths line up. Both `--write-baseline`
and `--baseline` work in `--cross-project` mode too.

### Cross-project mode

When several apps depend on a shared library, the question isn't "is there
duplication?" but "what duplication belongs in the shared library?" Pass each
consumer as a positional path and the library with `--shared`:

```sh
swift run swift-clone-detector --cross-project --min-mass 60 \
  --shared ../LintStudioUI \
  ../SwiftLintRuleStudio ../SwiftProjectLint ../SwiftFormatLint
```

Clones confined to a single project are dropped — only duplication that spans
project boundaries is reported, split into two actionable groups:

| Group | Meaning | Fix |
|---|---|---|
| **Hoist candidates** | the same code in ≥2 consumers, not in the shared library | extract it into the shared library, import everywhere |
| **Duplicated from shared** | a consumer re-copied code that already exists in the shared library | delete the copy, import the library's version |

Each file is assigned to the project with the longest path that leads to it, or for
a linked file, to the one that holds the file itself. The project name is the
last path component, or as many as it takes to tell two projects apart, such as
`App1/Sources` and `App2/Sources`. `--shared` does nothing without
`--cross-project`. A clone found only in shared projects is listed as duplicated
from shared too. Combines with `--type2` (default) or
`--type3`, and exits `2` when any cross-project clone is found.

## Specs

[`Specs/`](Specs/README.md) states these rules by example, as Gherkin scenarios
that `swift test` runs. Behaviour that looks like a bug, or is still to be decided,
is marked there too.

- **Files:** which ones [the paths lead to](Specs/Features/discovery/paths.feature),
  and which are left out [as generated](Specs/Features/discovery/generated_files.feature)
  or [by `--exclude`](Specs/Features/discovery/exclude_globs.feature).
- **Clones:** what a [renamed copy](Specs/Features/exact/renaming.feature) may change,
  [how large](Specs/Features/exact/thresholds.feature) a clone has to be, what
  [`--type3`](Specs/Features/near-miss/similarity.feature) calls a near copy and
  [which names it must share](Specs/Features/near-miss/shared_names.feature), and which
  [runs](Specs/Features/sequence/runs.feature) `--sequence` finds.
- **Reports:** how [several passes](Specs/Features/passes/combining.feature) combine,
  what [`--cross-project`](Specs/Features/cross-project/projects.feature) keeps, and
  what the [text, JSON and SARIF reports](Specs/Features/reports/formats.feature) say.
- **Builds:** when the command [exits with 0, 2 and 64](Specs/Features/command/exit_codes.feature),
  what a [baseline file](Specs/Features/baseline/file.feature) holds, and which edits
  [keep a clone known](Specs/Features/baseline/fingerprint.feature) to it.

[What users should be able to do](Specs/OUTCOMES.md) groups the same features by
outcome, and says what is missing.

## Limitations (by design)

- **Type-4 is out of scope.** Same behavior via a different implementation (e.g.
  a line-diff and a char-diff sharing one algorithm) has no structural overlap;
  that stays a reading-pass job.
- **Identifier renaming is consistent at confirmation, blind at hashing.** The
  hash that buckets candidates folds every identifier to one placeholder (fast,
  order-independent), so it over-approximates. Match confirmation then re-checks
  each bucket with a 1:1 renaming (first distinct identifier → `$ID0`, next →
  `$ID1`, reuse preserved), so two fragments match only if they reuse identifiers
  in the same pattern — e.g. an all-`Int` struct no longer matches a
  `String, Int, String` one. Renaming is still not type-aware: type names are
  renamed like any other identifier, so small fragments can still match across
  unrelated types. The default `--min-mass` and `--min-lines` leave out the
  smallest, such as a lone `let x: Int`; raise `--min-mass` to filter more.
- **Type-3 clustering is O(n²)** within each anchor-kind/size band. Fine for
  small-to-medium codebases; a large tree would want LSH over the vectors (also
  Deckard's approach) to scale.
