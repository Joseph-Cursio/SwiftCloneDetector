//
//  SourceInput.swift
//  SwiftCloneDetectorKit
//
//  One Swift file handed to a clone finder: its path (for reporting) and its
//  source text (for parsing).
//

/// A single source file to scan: its path, used only for reporting, and its
/// full text, which the finder parses.
public struct SourceInput: Sendable {
    public let path: String
    public let text: String

    public init(path: String, text: String) {
        self.path = path
        self.text = text
    }

    /// Whether `lhs` comes before `rhs`: by the bytes of their paths, which unlike a
    /// comparison of strings tells any two paths apart, then by those of their texts.
    static func areInPathOrder(_ lhs: Self, _ rhs: Self) -> Bool {
        if lhs.path.utf8.elementsEqual(rhs.path.utf8) {
            return lhs.text.utf8.lexicographicallyPrecedes(rhs.text.utf8)
        }
        return lhs.path.utf8.lexicographicallyPrecedes(rhs.path.utf8)
    }
}
