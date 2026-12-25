//
//  BaselineTests.swift
//  SwiftCloneDetectorKitTests
//
//  Covers the baseline fingerprint's stability (survives line drift, shifts on
//  shape change) and the partition that drives the "fail only on new" CI gate.
//

@testable import SwiftCloneDetectorKit
import Testing

@Suite("Baseline")
struct BaselineTests {
    private func instance(_ path: String, _ startLine: Int, _ endLine: Int) -> CloneInstance {
        CloneInstance(path: path, startLine: startLine, startColumn: 1, endLine: endLine, endColumn: 1)
    }

    private func cloneClass(
        _ instances: [CloneInstance],
        mass: Int = 100,
        codeHashes: [UInt64]? = nil,
        similarity: Double? = nil
    ) -> CloneClass {
        CloneClass(
            mass: mass,
            instances: instances,
            codeHashes: codeHashes ?? instances.map { _ in 1 },
            similarity: similarity
        )
    }

    @Test("fingerprint is stable when only line numbers drift")
    func stableAcrossLineDrift() {
        let original = cloneClass([instance("a.swift", 10, 20), instance("b.swift", 30, 40)])
        // Same files, same mass — code merely moved down the file.
        let moved = cloneClass([instance("a.swift", 110, 120), instance("b.swift", 230, 240)])
        #expect(cloneFingerprint(for: original) == cloneFingerprint(for: moved))
    }

    @Test("fingerprint is order-independent across instances")
    func orderIndependent() {
        let forward = cloneClass([instance("a.swift", 1, 5), instance("b.swift", 1, 5)])
        let reversed = cloneClass([instance("b.swift", 1, 5), instance("a.swift", 1, 5)])
        #expect(cloneFingerprint(for: forward) == cloneFingerprint(for: reversed))
    }

    @Test("fingerprint shifts when the file set changes")
    func differsOnFiles() {
        let original = cloneClass([instance("a.swift", 1, 5), instance("b.swift", 1, 5)])
        let elsewhere = cloneClass([instance("a.swift", 1, 5), instance("c.swift", 1, 5)])
        #expect(cloneFingerprint(for: original) != cloneFingerprint(for: elsewhere))
    }

    @Test("fingerprint shifts when mass changes")
    func differsOnMass() {
        let small = cloneClass([instance("a.swift", 1, 5), instance("b.swift", 1, 5)], mass: 100)
        let large = cloneClass([instance("a.swift", 1, 5), instance("b.swift", 1, 5)], mass: 250)
        #expect(cloneFingerprint(for: small) != cloneFingerprint(for: large))
    }

    @Test("fingerprint shifts when instance count changes")
    func differsOnInstanceCount() {
        let pair = cloneClass([instance("a.swift", 1, 5), instance("b.swift", 1, 5)])
        let triple = cloneClass([
            instance("a.swift", 1, 5), instance("b.swift", 1, 5), instance("c.swift", 1, 5)
        ])
        #expect(cloneFingerprint(for: pair) != cloneFingerprint(for: triple))
    }

    @Test("near-miss similarity bucket participates in identity")
    func differsOnSimilarityBucket() {
        let instances = [instance("a.swift", 1, 5), instance("b.swift", 1, 5)]
        let high = cloneClass(instances, similarity: 0.95)
        let low = cloneClass(instances, similarity: 0.80)
        #expect(cloneFingerprint(for: high) != cloneFingerprint(for: low))
        // Trivial float drift within the same percent bucket stays identical.
        let jitter = cloneClass(instances, similarity: 0.9501)
        #expect(cloneFingerprint(for: high) == cloneFingerprint(for: jitter))
    }

    @Test("partition separates known from new clones")
    func partitionSplits() {
        let known = cloneClass([instance("a.swift", 1, 5), instance("b.swift", 1, 5)])
        let fresh = cloneClass([instance("c.swift", 1, 5), instance("d.swift", 1, 5)])
        let split = Baseline(classes: [known]).partition([known, fresh])
        #expect(split.known.count == 1)
        #expect(split.new.count == 1)
        #expect(cloneFingerprint(for: split.new[0]) == cloneFingerprint(for: fresh))
    }

    // The two that were there may be any two of the three.
    @Test("of clones that share a fingerprint, no more are known than were recorded")
    func countsClonesThatShareAFingerprint() {
        let twins = [1, 11, 21].map { line in
            cloneClass([instance("a.swift", line, line + 5), instance("b.swift", line, line + 5)])
        }
        let other = cloneClass([instance("c.swift", 1, 5), instance("d.swift", 1, 5)])
        let baseline = Baseline(classes: twins.prefix(2) + [other])

        #expect(baseline.partition(Array(twins.prefix(1))).new.isEmpty)
        #expect(baseline.partition(Array(twins.prefix(2))).new.isEmpty)
        let split = baseline.partition(twins + [other])
        #expect(split.new.map { $0.instances[0].startLine } == [1, 11, 21])
        #expect(split.known.map { $0.instances[0].path } == ["c.swift"])
    }

    @Test("fingerprint shifts when the code of a copy changes, whichever comes first")
    func differsOnCode() {
        let instances = [instance("a.swift", 1, 5), instance("b.swift", 1, 5)]
        let original = cloneFingerprint(for: cloneClass(instances, codeHashes: [1, 2]))
        #expect(cloneFingerprint(for: cloneClass(instances, codeHashes: [2, 1])) == original)
        #expect(cloneFingerprint(for: cloneClass(instances, codeHashes: [1, 3])) != original)
    }

    // What each pass finds for `code` copied into two files.
    private func fingerprints(by pass: any ClonePass, of code: String, and other: String? = nil) -> [String] {
        pass.find(in: [SourceInput(path: "a.swift", text: code), SourceInput(path: "b.swift", text: other ?? code)])
            .map(cloneFingerprint)
    }

    private func body(_ name: String, _ sign: String, last: String = "<", extra: String = "") -> String {
        """
        func load() {
            let \(name) = first \(sign) second
            store(\(name), key)
            notify(\(name) \(last) limit)
            \(extra)
        }
        """
    }

    @Test("each pass tells other code of one size apart, but not renamed code")
    func passesFingerprintTheCode() {
        let exact: [any ClonePass] = [
            CloneFinder(normalization: .type2, minMass: 10),
            CloneFinder(normalization: .type1, minMass: 10),
            SequenceCloneFinder(normalization: .type2, minMass: 10),
            SequenceCloneFinder(normalization: .type1, minMass: 10),
        ]
        for pass in exact {
            let original = fingerprints(by: pass, of: body("sum", "+"))
            #expect(original.count == 1)
            #expect(fingerprints(by: pass, of: body("total", "+")) == original)
            #expect(fingerprints(by: pass, of: body("sum", "-")) != original)
            #expect(fingerprints(by: pass, of: body("sum", "+", last: ">")) != original)
        }
        // The clone is the same whether or not names had to match for it to be found.
        let code = body("sum", "+")
        #expect(fingerprints(by: exact[0], of: code) == fingerprints(by: exact[1], of: code))
    }

    // Two of the values are the same at first, and none is in the end.
    @Test("changing a value keeps the fingerprint, whichever values were the same")
    func ignoresValues() {
        func code(_ first: String, _ second: String, _ text: String) -> String {
            """
            func set() {
                let low = \(first)
                let high = \(second)
                show(low, high, "\(text)", "a")
            }
            """
        }
        let original = fingerprints(by: CloneFinder(minMass: 10), of: code("0", "0", "a"))
        #expect(original.count == 1)
        #expect(fingerprints(by: CloneFinder(minMass: 10), of: code("1", "2", "b")) == original)
    }

    @Test("a near-miss clone is told apart by the code of either copy")
    func nearMissFingerprintsTheCode() {
        let pass = NearMissFinder(minMass: 10, similarityThreshold: 0.5, minDistinctiveness: 0)
        func find(_ sign: String, _ otherSign: String) -> [String] {
            fingerprints(by: pass, of: body("sum", sign), and: body("sum", otherSign, extra: "log(key)"))
        }
        let original = find("+", "+")
        #expect(original.count == 1)
        #expect(find("+", "-") != original)
        #expect(find("-", "+") != original)
    }

    @Test("baseline entries are sorted by fingerprint for stable diffs")
    func baselineSorted() {
        let classes = (0..<8).map { index in
            cloneClass([instance("file\(index).swift", 1, 5), instance("other\(index).swift", 1, 5)])
        }
        let baseline = Baseline(classes: classes)
        let fingerprints = baseline.clones.map(\.fingerprint)
        #expect(fingerprints == fingerprints.sorted())
        #expect(baseline.version == Baseline.currentVersion)
    }
}
