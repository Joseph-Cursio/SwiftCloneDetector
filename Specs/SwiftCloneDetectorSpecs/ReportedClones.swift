//
//  ReportedClones.swift
//  SwiftCloneDetectorSpecs
//
//  The clones a JSON or SARIF report holds, read back from its text, so a feature
//  can say what a program that reads the report is told.
//

import Foundation
import Gherkin
import SwiftCloneDetectorKit

enum ReportedClones {
    /// Where one copy is in its file, which both formats write alike.
    struct Region: Decodable {
        let startLine: Int
        let startColumn: Int
        let endLine: Int
        let endColumn: Int

        func instance(in path: String) -> CloneInstance {
            CloneInstance(
                path: path,
                startLine: startLine,
                startColumn: startColumn,
                endLine: endLine,
                endColumn: endColumn
            )
        }
    }

    struct JSONReport: Decodable {
        let clones: [JSONClone]
    }

    struct JSONClone: Decodable {
        let pass: String?
        let instances: [JSONInstance]
    }

    /// The key of an instance that isn't one of its region's.
    enum PathKey: CodingKey {
        case path
    }

    struct JSONInstance: Decodable {
        let path: String
        let region: Region

        init(from decoder: any Decoder) throws {
            path = try decoder.container(keyedBy: PathKey.self).decode(String.self, forKey: .path)
            region = try Region(from: decoder)
        }
    }

    struct SARIFReport: Decodable {
        let runs: [SARIFRun]
    }

    struct SARIFRun: Decodable {
        let results: [SARIFResult]
    }

    struct SARIFResult: Decodable {
        let ruleId: String
        let locations: [SARIFLocation]
    }

    struct SARIFLocation: Decodable {
        let physicalLocation: SARIFPlace
    }

    struct SARIFPlace: Decodable {
        let artifactLocation: SARIFFile
        let region: Region
    }

    struct SARIFFile: Decodable {
        let uri: String
    }

    /// Each clone's `pass`, empty if the report gives none, and its places.
    static func inJSON(of scan: CloneWorld.Scan) throws -> [[String]] {
        try requireOneProject(scan)
        let text = jsonReport(scan.reported, fileCount: scan.files.count, nearMiss: scan.nearMiss)
        let report = try JSONDecoder().decode(JSONReport.self, from: Data(text.utf8))
        return report.clones.map { clone in
            [clone.pass ?? "", CloneTable.places(clone.instances.map { $0.region.instance(in: $0.path) })]
        }
    }

    /// The rule each clone is filed under, and its places.
    static func inSARIF(of scan: CloneWorld.Scan) throws -> [[String]] {
        try requireOneProject(scan)
        let text = sarifReport(scan.reported, nearMiss: scan.nearMiss)
        let report = try JSONDecoder().decode(SARIFReport.self, from: Data(text.utf8))
        return report.runs.flatMap(\.results).map { result in
            let places = result.locations.map(\.physicalLocation)
            return [result.ruleId, CloneTable.places(places.map { $0.region.instance(in: $0.artifactLocation.uri) })]
        }
    }

    /// A cross-project run has reports of its own.
    private static func requireOneProject(_ scan: CloneWorld.Scan) throws {
        try expect(scan.crossProject == nil, "This reads the report of a run without --cross-project.")
    }
}
