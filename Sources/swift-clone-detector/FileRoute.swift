//
//  FileRoute.swift
//  swift-clone-detector
//
//  One way the paths on the command line lead to a file. Two of them can lead to
//  the same one, and a file scanned twice would be a clone of itself.
//

import Foundation

/// A way from a path on the command line to a file.
struct FileRoute {
    /// What a report calls the file by this route: the path given, then the
    /// file's path under it.
    let name: String
    /// The file itself, the same for every route to it.
    let file: String
    /// Whether `name` is a symbolic link, to a file that is somewhere else.
    let isLink: Bool
    /// How many folders down the path given is.
    let depth: Int
    /// The place of the path given among the others, 0 for the first.
    let pathIndex: Int

    /// The route to `item` in the folder `path`, or to the file `path` if `item` is
    /// nil.
    init(path: String, item: String?, pathIndex: Int) {
        name = item.map { Self.join(path, $0) } ?? path
        file = Self.realPath(name)
        isLink = (try? FileManager.default.destinationOfSymbolicLink(atPath: name)) != nil
        if item == nil {
            // Where the path is, which for a link isn't where the file is.
            let folder = URL(fileURLWithPath: path).deletingLastPathComponent().path
            depth = Self.depth(of: folder) + 1
        } else {
            depth = Self.depth(of: path)
        }
        self.pathIndex = pathIndex
    }

    private static func join(_ folder: String, _ item: String) -> String {
        folder + (folder.hasSuffix("/") ? "" : "/") + item
    }

    private static func depth(of folder: String) -> Int {
        realPath(folder).split(separator: "/").count
    }

    /// The one absolute path a file has, however `path` is written: with links
    /// followed, no `.` or `..`, and in the letter case the file system keeps. Or
    /// `path` as it is if that can't be told, as for a broken link or a folder the
    /// user can't look into.
    private static func realPath(_ path: String) -> String {
        guard let resolved = realpath(path, nil) else {
            return path
        }
        defer { free(resolved) }
        return String(cString: resolved)
    }

    /// Whether to name the file by this route and not by `other`.
    ///
    /// The file's own folder comes before a link to it. Then the deepest path given
    /// wins, as `--cross-project` gives a file to the project with the longest path:
    /// with `. Library`, a file in the library is `Library/Fee.swift`, the library's,
    /// and not `./Library/Fee.swift`, the app's. Then the first path given does, and
    /// of two links in one folder, which the file system lists in any order, the
    /// first by name.
    func isBetter(than other: Self) -> Bool {
        if isLink != other.isLink {
            return other.isLink
        }
        return (-depth, pathIndex, name) < (-other.depth, other.pathIndex, other.name)
    }
}
