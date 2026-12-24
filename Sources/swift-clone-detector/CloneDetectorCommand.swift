//
//  CloneDetectorCommand.swift
//  swift-clone-detector
//
//  The command-line interface, built on swift-argument-parser. Parses options,
//  loads sources, runs the finder and renders results. Exit code is 2 when
//  clones are found, 0 when clean, and ArgumentParser's usage status otherwise.
//

import ArgumentParser
import SwiftCloneDetectorKit

// Defaults and bounds, named so they are not magic numbers and can be shared
// between option declarations and validation.
private let kDefaultMinMass = 20
private let kDefaultMinDistinctIdentifiers = 0
private let kDefaultSimilarity = 0.85
private let kMinMassFloor = 1
private let kMinDistinctFloor = 0
private let kDefaultMinLines = 2
// Chosen from the labelled cases, scored through `--all` rather than the near-miss
// pass alone, and checked against seven cases from repositories it was not tuned on.
private let kDefaultMinDistinctiveness = 1.55
// Chosen from all 32 labelled cases through `--all`: 0.25 is where the memberwise
// inits and the row parsers stop being reported, and no true case is lost until
// 0.35. Every case was used to find that window, so none is held out against it.
private let kDefaultMinIdentifierOverlap = 0.25
private let kMinLinesFloor = 1
let kSimilarityRange = 0.0...1.0
let kMinimumProjectRoots = 2
let kClonesFoundExitCode: Int32 = 2

@main
struct CloneDetectorCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: ToolInfo.name,
        abstract: "A Type-1/2/3 Swift clone detector built on SwiftSyntax.",
        discussion: """
        Type-1/2 match identical structure; --type3 finds copies that have \
        drifted by a few statements. Paths may be files or directories \
        (searched recursively) and default to the current directory. The exit \
        code is 2 when clones are found and 0 when clean.

        In --cross-project mode each positional path is a consumer project and \
        each --shared path is a library they depend on. Clones confined to one \
        project are dropped; the rest are flagged as hoist candidates \
        (duplicated across consumers — extract into the shared package) or as \
        duplicated-from-shared (a consumer re-copied shared code — import it \
        instead).
        """,
        version: ToolInfo.version
    )

    @Flag(name: .customLong("type1"), help: "Match exact clones only; do not normalize identifiers or literals.")
    var type1 = false

    @Flag(name: .customLong("type2"), help: "Also match renamed identifiers and literals (the default).")
    var type2 = false

    @Flag(
        name: [.customLong("type3"), .customLong("near")],
        help: "Near-miss clones: copies that drifted by inserted, removed or changed statements."
    )
    var nearMiss = false

    @Flag(
        name: .customLong("sequence"),
        help: "Detect duplicated runs of consecutive statements that aren't a single subtree."
    )
    var sequence = false

    @Flag(
        name: .customLong("all"),
        help: ArgumentHelp(
            "Run every pass and merge the results. No single pass finds everything: duplication "
                + "spanning more than one declaration is invisible to --type2 and --type3."
        )
    )
    var allPasses = false

    @Flag(name: .customLong("cross-project"), help: "Only report clones spanning two or more project roots.")
    var crossProject = false

    @Option(name: .customLong("min-mass"), help: "Minimum subtree size in AST nodes.")
    var minMass = kDefaultMinMass

    @Option(
        name: .customLong("min-distinct-identifiers"),
        help: "Drop fragments with fewer than this many distinct identifier tokens (0 = off)."
    )
    var minDistinctIdentifiers = kDefaultMinDistinctIdentifiers

    @Option(
        name: .customLong("min-lines"),
        help: ArgumentHelp(
            "Minimum lines a fragment must span (1 = off). --min-mass counts AST nodes, and "
                + "twenty of them fit on one line."
        )
    )
    var minLines = kDefaultMinLines

    @Flag(
        name: .customLong("uniform-weighting"),
        help: ArgumentHelp(
            "Weight every node kind equally in near-miss scoring. The default weights a kind by "
                + "how rare it is, so constructs every fragment carries stop deciding the score."
        )
    )
    var uniformWeighting = false

    @Option(
        name: .customLong("min-distinctiveness"),
        help: ArgumentHelp(
            "Skip near-miss fragments whose mean node-kind weight is below this (0 = off). "
                + "1.0 means the fragment uses only constructs every other fragment also uses."
        )
    )
    var minDistinctiveness = kDefaultMinDistinctiveness

    @Option(name: .customLong("similarity"), help: "Near-miss similarity threshold in [0, 1].")
    var similarity = kDefaultSimilarity

    @Option(
        name: .customLong("min-identifier-overlap"),
        help: ArgumentHelp(
            "Share of distinct identifiers, in [0, 1], two near-miss fragments or sequence runs "
                + "must have in common to be reported (0 = off). Structure alone matches unrelated "
                + "code of the same shape, such as two memberwise inits."
        )
    )
    var minIdentifierOverlap = kDefaultMinIdentifierOverlap

    @Option(
        name: .customLong("shared"),
        help: ArgumentHelp("Mark a project root as the shared package (repeatable).", valueName: "path")
    )
    var sharedPaths: [String] = []

    @Flag(
        name: .customLong("include-generated"),
        help: ArgumentHelp(
            "Also scan machine-written files. They are skipped by default: generated code is "
                + "duplicated by construction, and none of it is worth deduplicating."
        )
    )
    var includeGenerated = false

    @Option(
        name: .customLong("exclude"),
        help: ArgumentHelp(
            "Skip files whose path or name matches this glob, e.g. '*Tests.swift' (repeatable).",
            valueName: "glob"
        )
    )
    var excludePatterns: [String] = []

    @Option(name: .customLong("format"), help: "Output format: text, json, or sarif.")
    var format: OutputFormat = .text

    @Option(
        name: .customLong("baseline"),
        help: ArgumentHelp("Only report clones absent from this baseline file.", valueName: "path")
    )
    var baselinePath: String?

    @Option(
        name: .customLong("write-baseline"),
        help: ArgumentHelp("Write the current clones to this path as a baseline and exit.", valueName: "path")
    )
    var writeBaselinePath: String?

    @Argument(help: ArgumentHelp("Files or directories to scan.", valueName: "path"))
    var paths: [String] = []

    // type1 wins if both type flags are given; type2 is the implicit default.
    var normalization: Normalization {
        type1 ? .type1 : .type2
    }

    /// The passes this run will make.
    ///
    /// The flags used to be mutually exclusive with an undocumented precedence —
    /// `--type3 --sequence` silently ran only the sequence pass. They are now
    /// additive, because the passes look for different shapes and each is blind
    /// to the others'. Naming none still means the subtree pass alone.
    var passes: [DetectionPass] {
        if allPasses {
            return DetectionPass.allCases
        }
        var selected: [DetectionPass] = []
        if type1 || type2 || (!nearMiss && !sequence) {
            selected.append(.subtree)
        }
        if nearMiss {
            selected.append(.nearMiss)
        }
        if sequence {
            selected.append(.sequence)
        }
        return selected
    }

    /// The files and folders this run reads: the current directory if no path is
    /// given, and the shared projects too under `--cross-project`.
    var scanPaths: [String] {
        if crossProject {
            return paths + sharedPaths
        }
        return paths.isEmpty ? ["."] : paths
    }

    /// Whether the whole report is near-miss, which is only true when that is the
    /// single pass. A mixed report labels each class instead.
    var reportsNearMiss: Bool {
        passes == [.nearMiss]
    }

    func validate() throws {
        guard minMass >= kMinMassFloor else {
            throw ValidationError("--min-mass must be at least \(kMinMassFloor).")
        }
        guard minDistinctIdentifiers >= kMinDistinctFloor else {
            throw ValidationError("--min-distinct-identifiers must be at least \(kMinDistinctFloor).")
        }
        guard minLines >= kMinLinesFloor else {
            throw ValidationError("--min-lines must be at least \(kMinLinesFloor).")
        }
        guard kSimilarityRange.contains(similarity) else {
            throw ValidationError(
                "--similarity must be within \(kSimilarityRange.lowerBound)...\(kSimilarityRange.upperBound)."
            )
        }
        guard kSimilarityRange.contains(minIdentifierOverlap) else {
            throw ValidationError(
                "--min-identifier-overlap must be within "
                    + "\(kSimilarityRange.lowerBound)...\(kSimilarityRange.upperBound)."
            )
        }
    }
}
