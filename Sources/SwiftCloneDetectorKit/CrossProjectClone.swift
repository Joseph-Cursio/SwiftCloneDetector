//
//  CrossProjectClone.swift
//  SwiftCloneDetectorKit
//
//  A clone class whose instances span more than one project, annotated with the
//  projects it touches and what to do about it.
//

/// A clone class whose instances span more than one project, annotated with the
/// projects it touches and what to do about it.
public struct CrossProjectClone: Sendable {
    public let cloneClass: CloneClass
    /// The name of each project the clone spans, sorted. Two projects of one name
    /// are both listed.
    public let projects: [String]
    public let kind: CrossProjectKind

    public init(cloneClass: CloneClass, projects: [String], kind: CrossProjectKind) {
        self.cloneClass = cloneClass
        self.projects = projects
        self.kind = kind
    }
}
