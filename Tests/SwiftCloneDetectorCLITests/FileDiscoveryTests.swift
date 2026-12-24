//
//  FileDiscoveryTests.swift
//  SwiftCloneDetectorCLITests
//
//  Several ways to one file: it is scanned once, under one name. Overlapping
//  relative paths are in Specs/Features/discovery/paths.feature. These are the
//  ones a scenario can't write: absolute paths, `..`, links and letter case.
//

import Foundation
@testable import swift_clone_detector
import SwiftCloneDetectorKit
import Testing

@Suite("FileDiscovery")
struct FileDiscoveryTests {
    /// Make a folder holding `files`, and `links` from a path in it to where each
    /// leads, relative to the link's own folder.
    private func withTree(
        _ files: [String],
        links: [String: String] = [:],
        _ body: (String) throws -> Void
    ) throws {
        let manager = FileManager.default
        let root = manager.temporaryDirectory.appendingPathComponent("Discovery-\(UUID().uuidString)")
        defer { try? manager.removeItem(at: root) }
        for path in files + links.keys {
            let folder = root.appendingPathComponent(path).deletingLastPathComponent()
            try manager.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        for path in files {
            try Data("struct Placeholder {}\n".utf8).write(to: root.appendingPathComponent(path))
        }
        for (path, destination) in links {
            try manager.createSymbolicLink(
                atPath: root.appendingPathComponent(path).path,
                withDestinationPath: destination
            )
        }
        try body(root.path)
    }

    /// The names of the files `paths` lead to, all relative to `root`, in order.
    private func names(_ paths: [String], in root: String, excluding patterns: [String] = []) -> [String] {
        loadSwiftFiles(paths: paths.map { "\(root)/\($0)" }, excluding: patterns)
            .map { String($0.path.dropFirst(root.count + 1)) }
            .sorted()
    }

    @Test("a path with .. leads to the same files as one without")
    func parentFolder() throws {
        try withTree(["Sources/Cart.swift", "Tests/CartTests.swift"]) { root in
            #expect(names(["Sources", "Tests/../Sources"], in: root) == ["Sources/Cart.swift"])
        }
    }

    @Test("an absolute path and one through a link are one folder, named by the first")
    func linkedFolder() throws {
        try withTree(["Sources/Cart.swift"], links: ["Link": "Sources"]) { root in
            #expect(names(["Sources", "Link"], in: root) == ["Sources/Cart.swift"])
            #expect(names(["Link", "Sources"], in: root) == ["Link/Cart.swift"])
        }
    }

    @Test("a file is named by its own folder and not by a link, whichever is given first")
    func linkedFile() throws {
        try withTree(["Library/Fee.swift"], links: ["App/Shared/Fee.swift": "../../Library/Fee.swift"]) { root in
            #expect(names(["App", "Library"], in: root) == ["Library/Fee.swift"])
            #expect(names(["Library", "App"], in: root) == ["Library/Fee.swift"])
            // Not even by a deeper path.
            #expect(names(["App/Shared", "Library"], in: root) == ["Library/Fee.swift"])
            // The link is all that leads to it here.
            #expect(names(["App"], in: root) == ["App/Shared/Fee.swift"])
        }
    }

    @Test("two links to one file are one, named by the first in order")
    func twoLinks() throws {
        let links = ["App/B.swift": "../Fee.swift", "App/A.swift": "../Fee.swift", "App/C.swift": "../Fee.swift"]
        try withTree(["Fee.swift"], links: links) { root in
            #expect(names(["App"], in: root) == ["App/A.swift"])
        }
    }

    @Test("a broken link is left out")
    func brokenLink() throws {
        try withTree(["Sources/Cart.swift"], links: ["Sources/Gone.swift": "Nowhere.swift"]) { root in
            #expect(names(["Sources"], in: root) == ["Sources/Cart.swift"])
        }
    }

    @Test("two files with the same text are two files")
    func sameText() throws {
        try withTree(["A/Cart.swift", "B/Cart.swift"]) { root in
            #expect(names(["A", "B"], in: root) == ["A/Cart.swift", "B/Cart.swift"])
        }
    }

    // Where a disk tells upper from lower case, "sources" is no folder, and is ignored.
    @Test("a path in another letter case leads to the same files")
    func letterCase() throws {
        try withTree(["Sources/Cart.swift"]) { root in
            #expect(names(["Sources", "sources"], in: root) == ["Sources/Cart.swift"])
        }
    }

    @Test("a link given by its own path gives way to the file's folder too, whichever is first")
    func linkGivenDirectly() throws {
        try withTree(["Core/Fee.swift"], links: ["App/UI/Fee.swift": "../../Core/Fee.swift"]) { root in
            #expect(names(["App/UI/Fee.swift", "Core"], in: root) == ["Core/Fee.swift"])
            #expect(names(["Core", "App/UI/Fee.swift"], in: root) == ["Core/Fee.swift"])
            #expect(names(["App/UI/Fee.swift"], in: root) == ["App/UI/Fee.swift"])
        }
    }

    @Test("a file is left out by a glob only if each of its names is matched")
    func excludedByEveryName() throws {
        let library = "../../Library/Fee.swift"
        let links = ["App/Generated/Fee.swift": library, "App/UI/Fee.swift": library]
        try withTree(["Library/Fee.swift"], links: links) { root in
            // The names that are left, the best first.
            #expect(names(["."], in: root, excluding: ["*/Generated/*"]) == ["./Library/Fee.swift"])
            #expect(names(["."], in: root, excluding: ["*/Library/*"]) == ["./App/Generated/Fee.swift"])
            #expect(names(["App"], in: root, excluding: ["*/Generated/*"]) == ["App/UI/Fee.swift"])
            #expect(names([".", "Library"], in: root, excluding: ["*/Library/*", "*/App/*"]).isEmpty)
        }
    }

    // Two clones of one size are reported in the order their files are read in.
    @Test("the files are in the order they are first found")
    func order() throws {
        try withTree(["C.swift", "A.swift", "D.swift", "B.swift"]) { root in
            let paths = ["C.swift", "A.swift", "./C.swift", "D.swift", "B.swift", "A.swift"]
            let found = loadSwiftFiles(paths: paths.map { "\(root)/\($0)" }, excluding: [])
            #expect(found.map(\.path) == ["C", "A", "D", "B"].map { "\(root)/\($0).swift" })
        }
    }

    // As in a folder the user can't look into, where a file may still be readable.
    @Test("a file whose real path can't be told goes by the path given")
    func unresolvable() {
        let route = FileRoute(path: "/nowhere/Cart.swift", item: nil, pathIndex: 0)
        #expect(route.file == "/nowhere/Cart.swift")
        #expect(!route.isLink)
    }

    // The library's file is linked into the app, which is no copy of it.
    @Test("a file linked into an app belongs to the library", arguments: ["App", "App/Fee.swift"])
    func linkedFileInCrossProject(app: String) throws {
        try withTree(["Library/Fee.swift"], links: ["App/Fee.swift": "../Library/Fee.swift"]) { root in
            let roots = projectRoots(consumers: ["\(root)/\(app)"], shared: ["\(root)/Library"])
            let files = loadSwiftFiles(paths: roots.map(\.path), excluding: [])
            let owners = files.map { CrossProjectAnalyzer(roots: roots).project(for: $0.path)?.name }
            #expect(owners == ["Library"])
        }
    }
}
