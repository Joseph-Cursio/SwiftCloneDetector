//
//  CommandLineSupport.swift
//  swift-clone-detector
//
//  File discovery and the console reporter. Kept out of the command definition
//  so it stays a thin argument-parsing shell.
//

import Foundation
import SwiftCloneDetectorKit

/// Build the project-root set: each consumer path plus each shared path, named
/// by its last path component, or by more of them where two roots share it.
func projectRoots(consumers: [String], shared: [String]) -> [ProjectRoot] {
    let paths = consumers + shared
    return consumers.map { ProjectRoot(name: projectName(for: $0, among: paths), path: $0) }
        + shared.map { ProjectRoot(name: projectName(for: $0, among: paths), path: $0, isShared: true) }
}

/// The shortest end of `path` that no other path in `paths` also ends with, so a
/// report that names `App1/Sources` and `App2/Sources` says which is which. All of
/// `path` if another path ends with the whole of it.
func projectName(for path: String, among paths: [String]) -> String {
    let components = path.split(separator: "/")
    let others = paths
        .map { $0.split(separator: "/") }
        .filter { $0 != components }
    let length = components.indices
        .map { $0 + 1 }
        .first { length in
            others.allSatisfy { $0.suffix(length) != components.suffix(length) }
        }
    let name = components.suffix(length ?? components.count).joined(separator: "/")
    return name.isEmpty ? path : name
}

// Skip generated/derived trees: SwiftPM build dirs (.build, .build-coverage,
// index-build), Xcode DerivedData, .swiftpm, and .git. Crucially this drops the
// dependency *checkouts* nested under .build*, which are vendored copies of
// other packages — not duplication the user wrote.
private let kExcludedDirectoryNames: Set<String> = [".swiftpm", "DerivedData", ".git"]

func isInBuildArtifact(_ relativePath: String) -> Bool {
    relativePath.split(separator: "/").contains { component in
        component.hasPrefix(".build") || kExcludedDirectoryNames.contains(String(component))
    }
}

// A file is excluded when any `--exclude` glob matches its full path or its bare
// file name. `fnmatch` runs without FNM_PATHNAME, so `*` spans directories —
// `*Tests.swift` and `*/Generated/*` both work.
func isExcluded(_ path: String, patterns: [String]) -> Bool {
    guard !patterns.isEmpty else {
        return false
    }
    let noFlags: Int32 = 0
    let matched: Int32 = 0
    let basename = URL(fileURLWithPath: path).lastPathComponent
    return patterns.contains { pattern in
        fnmatch(pattern, path, noFlags) == matched || fnmatch(pattern, basename, noFlags) == matched
    }
}

/// The Swift files `paths` lead to, each once however many of them lead to it, in the
/// order they are first found. A file whose every name a glob in `patterns` matches is
/// left out.
func loadSwiftFiles(paths: [String], excluding patterns: [String]) -> [SourceInput] {
    var files: [String] = []
    var routes: [String: FileRoute] = [:]
    for (pathIndex, path) in paths.enumerated() {
        for route in swiftFiles(at: path, pathIndex: pathIndex) where !isExcluded(route.name, patterns: patterns) {
            guard let known = routes[route.file] else {
                files.append(route.file)
                routes[route.file] = route
                continue
            }
            if route.isBetter(than: known) {
                routes[route.file] = route
            }
        }
    }

    return files.compactMap { routes[$0]?.name }.compactMap { name in
        guard let text = try? String(contentsOfFile: name, encoding: .utf8) else {
            return nil
        }
        return SourceInput(path: name, text: text)
    }
}

/// The routes to the Swift files in the folder `path`, or to `path` if it is one.
private func swiftFiles(at path: String, pathIndex: Int) -> [FileRoute] {
    let fileManager = FileManager.default
    var isDirectory: ObjCBool = false
    guard fileManager.fileExists(atPath: path, isDirectory: &isDirectory) else {
        return []
    }
    guard isDirectory.boolValue else {
        return path.hasSuffix(".swift") ? [FileRoute(path: path, item: nil, pathIndex: pathIndex)] : []
    }
    let routes = fileManager.enumerator(atPath: path)?.compactMap { element -> FileRoute? in
        guard let item = element as? String, item.hasSuffix(".swift"), !isInBuildArtifact(item) else {
            return nil
        }
        return FileRoute(path: path, item: item, pathIndex: pathIndex)
    }
    return routes ?? []
}

/// Say how many machine-written files were left unscanned, and how to include them.
/// Silent when there were none, so an ordinary run gains no line.
func reportSkippedGenerated(_ count: Int) {
    guard count > 0 else {
        return
    }
    print("(\(count) generated file(s) skipped; pass --include-generated to scan them.)")
}

/// The type of clone a run of `passes` reports, to go before "clones", or nothing
/// for several passes: each clone then has a label of its own.
private func typeLabel(for passes: [DetectionPass]) -> String {
    guard passes.count == 1, let pass = passes.first else {
        return ""
    }
    return "\(pass.cloneType) "
}

/// The console report of the clone classes that `passes` found.
func textReport(_ classes: [CloneClass], fileCount: Int, passes: [DetectionPass]) -> String {
    let label = typeLabel(for: passes)

    guard !classes.isEmpty else {
        return "No \(label)clones found across \(fileCount) file(s)."
    }

    var lines: [String] = []
    var duplicatedLines = 0
    for (index, cloneClass) in classes.enumerated() {
        let first = cloneClass.instances[0]
        let lineSpan = first.endLine - first.startLine + 1
        duplicatedLines += lineSpan * (cloneClass.instances.count - 1)

        lines += [
            "",
            "Clone #\(index + 1) — \(cloneClass.instances.count) instances, "
                + "\(cloneClass.mass) nodes (~\(lineSpan) lines)"
                + "\(closingNote(for: cloneClass, passes: passes)):",
        ]
        lines += cloneClass.instances.map { "  \($0.path):\($0.startLine)-\($0.endLine)" }
    }

    lines += [
        "",
        "Found \(classes.count) \(label)clone class(es) across \(fileCount) file(s); "
            + "~\(duplicatedLines) duplicated line(s).",
    ]
    if passes.count > 1 {
        let byPass = DetectionPass.allCases
            .map { pass in (pass, classes.filter { $0.pass == pass }.count) }
            .filter { $0.1 > 0 }
            .map { "\($0.1) \($0.0.label)" }
        lines.append("  " + byPass.joined(separator: ", ") + " — each pass sees shapes the others cannot.")
    }
    return lines.joined(separator: "\n")
}

/// The console report of the cross-project clones that `passes` found.
func textReportCrossProject(
    _ clones: [CrossProjectClone],
    roots: [ProjectRoot],
    fileCount: Int,
    passes: [DetectionPass]
) -> String {
    let label = typeLabel(for: passes)
    let sharedNames = roots.filter(\.isShared).map(\.name)
    let sharedLabel = sharedNames.isEmpty ? "the shared package" : sharedNames.joined(separator: ", ")

    guard !clones.isEmpty else {
        return "No cross-project \(label)clones found across \(fileCount) file(s) "
            + "in \(roots.count) project(s)."
    }

    let hoist = clones.filter { $0.kind == .hoistCandidate }
    let copied = clones.filter { $0.kind == .duplicatedFromShared }
    var lines: [String] = []

    if !hoist.isEmpty {
        lines += ["", "HOIST CANDIDATES — duplicated across consumers, extract into \(sharedLabel):"]
        lines += groupLines(hoist, passes: passes)
    }

    if !copied.isEmpty {
        lines += ["", "DUPLICATED FROM SHARED — a consumer re-copied \(sharedLabel); import it instead:"]
        lines += groupLines(copied, passes: passes)
    }

    lines += [
        "",
        "Found \(clones.count) cross-project \(label)clone class(es): "
            + "\(hoist.count) to hoist, \(copied.count) re-copied from shared.",
    ]
    return lines.joined(separator: "\n")
}

private func groupLines(_ clones: [CrossProjectClone], passes: [DetectionPass]) -> [String] {
    clones.enumerated().flatMap { offset, clone in
        let cloneClass = clone.cloneClass
        let first = cloneClass.instances[0]
        let lineSpan = first.endLine - first.startLine + 1
        let headline = "  #\(offset + 1) — \(cloneClass.instances.count) instances, "
            + "\(cloneClass.mass) nodes (~\(lineSpan) lines), in \(clone.projects.joined(separator: " + "))"
            + closingNote(for: cloneClass, passes: passes)
        return [headline] + cloneClass.instances.map { "      \($0.path):\($0.startLine)-\($0.endLine)" }
    }
}
