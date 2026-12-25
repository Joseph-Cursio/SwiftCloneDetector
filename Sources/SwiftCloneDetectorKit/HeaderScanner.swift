//
//  HeaderScanner.swift
//  SwiftCloneDetectorKit
//
//  Finds the comments above a file's first line of code.
//

/// Reads a file line by line up to its first code, keeping track of being inside
/// a block comment, whose lines need not start with a star.
struct HeaderScanner {
    private(set) var comments: [HeaderComment] = []
    private(set) var isInHeader = true

    /// How many block comments are open. Swift's nest.
    private var depth = 0
    private var isInDocumentation = false

    /// The line of backticks or tildes that opened the code example being read.
    private var fence: Substring?

    /// Whether the line before this one said something, so that this one can go on.
    private var canRunOn = false

    /// How many comments stand above the last blank line.
    private var countAboveBlankLine = 0

    mutating func read(_ line: Substring) {
        var rest = line.drop(while: \.isWhitespace)
        if rest.isEmpty || (depth == 0 && rest.hasPrefix("#!")) {
            canRunOn = false
            if depth == 0 {
                countAboveBlankLine = comments.count
            }
            return
        }
        while rest.isEmpty == false {
            if depth > 0 {
                readBlock(&rest)
            } else if rest.hasPrefix("//") {
                readLineComment(rest)
                return
            } else if rest.hasPrefix("/*") {
                isInDocumentation = rest.hasPrefix("/**") && rest.hasPrefix("/***") == false
                depth = 1
                rest = rest.dropFirst(2)
            } else {
                end(atCode: rest)
                return
            }
            rest = rest.drop(while: \.isWhitespace)
        }
    }

    /// Ends a header that no code has ended yet, because the file or the lines to
    /// read did.
    mutating func finish() {
        if isInHeader {
            end(atCode: "")
        }
    }

    /// Ends the header. Documentation with no blank line between it and `code`
    /// describes it, unless that is an import or a condition, which can't be
    /// documented.
    private mutating func end(atCode code: Substring) {
        isInHeader = false
        let isImport = code.split(separator: " ").contains("import")
        guard isImport == false, code.hasPrefix("#") == false else {
            return
        }
        for index in comments.indices.dropFirst(countAboveBlankLine) {
            comments[index].describesDeclaration = comments[index].isDocumentation
        }
    }

    private mutating func readLineComment(_ rest: Substring) {
        let slashes = rest.prefix { $0 == "/" }.count
        let text = rest.dropFirst(slashes)
        let isDocumentation = slashes == 3
        let indent = text.prefix(while: \.isWhitespace).count
        // Below a blank line, Markdown takes a line this far in for a code example.
        if isDocumentation, indent > 4, canRunOn == false, comments.last?.isDocumentation == true {
            return
        }
        add(text, isDocumentation: isDocumentation)
    }

    /// Reads what is left of a line inside a block comment, up to the comment's end.
    private mutating func readBlock(_ rest: inout Substring) {
        let start = rest
        while rest.isEmpty == false {
            if rest.hasPrefix("*/") {
                depth -= 1
                if depth == 0 {
                    add(start[..<rest.startIndex], isDocumentation: isInDocumentation)
                    canRunOn = false
                    fence = nil
                    rest = rest.dropFirst(2)
                    return
                }
                rest = rest.dropFirst(2)
            } else if rest.hasPrefix("/*") {
                depth += 1
                rest = rest.dropFirst(2)
            } else {
                rest = rest.dropFirst()
            }
        }
        add(start, isDocumentation: isInDocumentation)
    }

    /// Adds a line of a comment, unless it is blank or part of a code example.
    private mutating func add(_ line: Substring, isDocumentation: Bool) {
        let words = line.drop { $0.isWhitespace || $0 == "*" }
        guard words.isEmpty == false, isCodeExample(words) == false else {
            canRunOn = false
            return
        }
        let comment = HeaderComment(text: String(words), isDocumentation: isDocumentation)
        if canRunOn, let last = comments.last, last.runsOn(to: comment) {
            comments[comments.count - 1].append(comment)
        } else {
            comments.append(comment)
        }
        canRunOn = true
    }

    /// Whether `words` are in a fenced code example, or are one of its two fences.
    private mutating func isCodeExample(_ words: Substring) -> Bool {
        if let open = fence {
            if words.hasPrefix(open) {
                fence = nil
            }
            return true
        }
        if words.hasPrefix("```") || words.hasPrefix("~~~") {
            fence = words.prefix { $0 == words.first }
            return true
        }
        return false
    }
}
