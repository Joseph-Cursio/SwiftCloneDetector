//
//  HeaderComment.swift
//  SwiftCloneDetectorKit
//
//  Reads the comments above a file's first line of code, without parsing it.
//

/// Something said in the comments above a file's first line of code: one line of
/// a comment, with any lines that carry its sentence on.
struct HeaderComment: Equatable {
    /// The words, without the comment's delimiters. The stars or dashes that frame
    /// a line are kept, and so are the line breaks.
    private(set) var text: String

    /// Whether this is written as a documentation comment.
    let isDocumentation: Bool

    /// Whether this documents the declaration below it, rather than the file.
    var describesDeclaration = false

    /// How far into the file to look. A comment below a long licence banner is
    /// still in the header, and the cost must not grow with the file.
    private static let lineLimit = 40

    /// The comments of `source` before its first code, within the first 40 lines.
    static func all(in source: String) -> [Self] {
        let lines = source.split(
            maxSplits: lineLimit,
            omittingEmptySubsequences: false,
            whereSeparator: isLineEnding
        )
        var scanner = HeaderScanner()
        for line in lines.prefix(lineLimit) where scanner.isInHeader {
            scanner.read(line)
        }
        scanner.finish()
        return scanner.comments
    }

    /// Whether `character` ends a line of Swift. CR LF is one `Character`, equal to
    /// neither of its halves, so a file saved on Windows has no `"\n"` to split on.
    private static func isLineEnding(_ character: Character) -> Bool {
        character == "\n" || character == "\r\n" || character == "\r"
    }

    /// Whether a sentence begun here may run on to `next`, which has to start with a
    /// small letter. A name alone on its line, a directive such as
    /// `swiftlint:disable all` and a copyright line are no sentences.
    ///
    /// A title of several words can't be told from a sentence, so a marker in small
    /// letters right below one is missed.
    func runsOn(to next: Self) -> Bool {
        isDocumentation == next.isDocumentation
            && next.text.first?.isLowercase == true
            && text.contains(" ")
            && text.prefixMatch(of: #/[\w\-]+:\w|swift-tools-version:/#) == nil
            && text.lowercased().prefixMatch(of: #/copyright|©|\(c\)|created by/#) == nil
    }

    mutating func append(_ next: Self) {
        text += "\n" + next.text
    }
}
