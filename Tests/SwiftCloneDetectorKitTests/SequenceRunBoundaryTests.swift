//
//  SequenceRunBoundaryTests.swift
//  SwiftCloneDetectorKitTests
//
//  Covers where a sequence run ends: a copied run is found whatever is next to it,
//  also when a longer one matches but can't be reported.
//

@testable import SwiftCloneDetectorKit
import Testing

@Suite("Sequence run boundaries")
struct SequenceRunBoundaryTests {
    private let run = "let total = base + offset\nnotify(total, observer)"

    // The lines of each instance, sorted by start.
    private func lines(_ classes: [CloneClass]) -> [[ClosedRange<Int>]] {
        classes.map { cloneClass in
            cloneClass.instances.map { $0.startLine...$0.endLine }.sorted { $0.lowerBound < $1.lowerBound }
        }
    }

    // One function for each pair, with `run` between its two lines: the first has it on
    // lines 3-4, the next on 9-10, then 15-16.
    private func bodies(_ around: [(before: String, after: String)]) -> SourceInput {
        let functions = around.enumerated().map { index, lines in
            "func body\(index)() {\n\(lines.before)\n\(run)\n\(lines.after)\n}"
        }
        return SourceInput(path: "a.swift", text: functions.joined(separator: "\n"))
    }

    // `log` has one shape in both bodies, but logs a name of the run in only one.
    @Test("a run ends before a statement that breaks the renaming")
    func endsBeforeTheRenamingBreaks() {
        let input = bodies([("guard ready else { return }", "log(total)"), ("counter += 1", "log(other)")])
        #expect(lines(SequenceCloneFinder(minMass: 10).find(in: [input])) == [[3...4, 9...10]])
    }

    @Test("a run starts after a statement that breaks the renaming")
    func startsAfterTheRenamingBreaks() {
        let input = bodies([("log(base)", "guard ready else { return }"), ("log(other)", "counter += 1")])
        #expect(lines(SequenceCloneFinder(minMass: 10).find(in: [input])) == [[3...4, 9...10]])
    }

    // Every line has one shape. Lines 2-3 repeat other names than the copied run does, and
    // overlap it, so they must not take its place.
    @Test("a run that overlaps one of another renaming is reported")
    func tellsRenamingsApartBeforeOverlaps() {
        let text = """
        func alpha() {
            load(page, size, disk)
            load(page, page, disk)
            load(size, line, disk)
        }
        func beta() {
            guard ready else { return }
            load(page, page, disk)
            load(size, line, disk)
        }
        """
        let input = SourceInput(path: "a.swift", text: text)
        #expect(lines(SequenceCloneFinder(minMass: 10).find(in: [input])) == [[3...4, 8...9]])
    }

    // Lines 9-11 and 21-23 each start inside a run that is found before them, but go on
    // past its end.
    @Test("a run that starts inside others and goes on past them is reported")
    func reportsRunsThatCross() {
        let text = """
        func one() {
            let total = base + offset
            toggle.flip()
            if total > limit { stop() }
            counter += 1
        }
        func two() {
            let total = base + offset
            notify(total, observer)
            cache[key] = total
            for item in items { drop(item) }
        }
        func three() {
            let total = base + offset
            notify(total, observer)
            cache[key] = total
            return total
        }
        func four() {
            if total > limit { stop() }
            notify(total, observer)
            cache[key] = total
            for item in items { drop(item) }
        }
        func five() {
            if total > limit { stop() }
            notify(total, observer)
            cache[key] = total
            guard ready else { return }
        }
        """
        let input = SourceInput(path: "a.swift", text: text)
        let found = Set(lines(SequenceCloneFinder(minMass: 10).find(in: [input])))
        #expect(found == [[8...10, 14...16], [20...22, 26...28], [9...11, 21...23]])
    }

    // All three match over the run; only the first two go on matching after it.
    @Test("a copy that ends earlier than the others is reported with them")
    func reportsTheShorterRunOfThree() {
        let input = bodies([
            ("counter += 1", "log(total)"),
            ("guard ready else { return }", "log(total)"),
            ("toggle.flip()", "log(other)"),
        ])
        let classes = SequenceCloneFinder(minMass: 10).find(in: [input])
        #expect(lines(classes) == [[3...5, 9...11], [3...4, 9...10, 15...16]])
    }

    @Test("a run inside one that shares too few names is reported")
    func findsTheRunInsideAGatedOne() {
        let input = bodies([
            ("counter += 1", "send(aa, bb, cc, dd, ee, ff, gg, hh)"),
            ("guard ready else { return }", "mail(ii, jj, kk, ll, mm, nn, oo, pp)"),
        ])
        let ungated = SequenceCloneFinder(minMass: 10, minIdentifierOverlap: 0)
        #expect(lines(ungated.find(in: [input])) == [[3...5, 9...11]])
        let gated = SequenceCloneFinder(minMass: 10, minIdentifierOverlap: 0.5)
        #expect(lines(gated.find(in: [input])) == [[3...4, 9...10]])
    }

    private func repeating(_ statements: [String]) -> SourceInput {
        SourceInput(path: "a.swift", text: "func corner() {\n\(statements.joined(separator: "\n"))\n}")
    }

    // Three statements match, at 2-4 and 4-6, but overlap. The pattern is there twice from
    // the first statement, and twice from the second, which is not another clone.
    @Test("a pattern that goes on for part of a turn is reported once")
    func reportsARepetitionOnce() {
        let move = "pen.move(by: side, width)"
        let turn = "turn(pen, angle)"
        let classes = SequenceCloneFinder(minMass: 10).find(in: [repeating([move, turn, move, turn, move])])
        #expect(lines(classes) == [[2...3, 4...5]])
    }

    // Move-turn is there twice, from the second `move`. Turn-move is there three times, and
    // its last turn would be lost if it was taken for the same.
    @Test("a shifted repetition with more turns is reported too")
    func reportsTheRepetitionWithMoreTurns() {
        let turn = ["turn(pen, angle, side)", "pen.move(by: side, width)"]
        let input = repeating(["pen.move(by: angle, width)"] + turn + turn + turn)
        let classes = SequenceCloneFinder(minMass: 10).find(in: [input])
        #expect(lines(classes).contains([3...4, 5...6, 7...8]))
    }

    // The second block still has a name of the first, so it matches neither of the others as
    // a whole. Lines 3-5 and 6-8 are side by side, but the first and third block are no part
    // of that repetition.
    @Test("a repetition does not hide a copy on either side of it")
    func keepsACopyAroundARepetition() {
        let blocks = [("header", "header"), ("footer", "header"), ("sidebar", "sidebar")].flatMap { made, added in
            ["let \(made) = makeView(title, style)", "stack.add(\(added), spacing)", "log(stack, spacing)"]
        }
        let classes = SequenceCloneFinder().find(in: [repeating(blocks)])
        #expect(lines(classes).contains([2...4, 8...10]))
    }

    // Lines 4-5 and 6-7 are side by side. The copies on lines 3-4 and 7-8 each overlap them,
    // but are two turns apart, and what is between them doesn't match.
    @Test("copies that only overlap a repetition are not taken for a turn of it")
    func keepsCopiesFurtherApartThanATurn() {
        let input = repeating([
            "turn(side, one, angle)",
            "move(one, side)", "turn(side, one, angle)",
            "move(two, side)", "turn(side, one, angle)",
            "move(three, side)", "turn(side, three, angle)",
        ])
        let classes = SequenceCloneFinder(minMass: 10).find(in: [input])
        #expect(lines(classes) == [[3...4, 7...8], [4...5, 6...7]])
    }

    // Each line pair is a value and a check of it. From the third on, the checked text is
    // another one, so a check matches the value after it four times, but the pairs only by two.
    @Test("pairs are reported as pairs, whatever repetition there is across them")
    func keepsPairsNextToALongerRepetition() {
        let pairs = (0..<4).flatMap { index in
            let checked = index < 2 ? "n\(index)" : "x\(index)"
            return ["let user\(index) = User(\"n\(index)\", role)", "check(user\(index).name == \"\(checked)\")"]
        }
        let classes = SequenceCloneFinder(minMass: 10).find(in: [repeating(pairs)])
        #expect(lines(classes).contains([2...3, 4...5]))
        #expect(lines(classes).contains([6...7, 8...9]))
    }

    // The last two statements are no whole turn, but are a run copied from each of the others.
    @Test("a run left over after the last whole turn is reported")
    func reportsWhatIsLeftOfARepetition() {
        let turn = ["pen.move(by: side, width)", "turn(pen, angle)", "if done { stop(pen) }"]
        let classes = SequenceCloneFinder(minMass: 10).find(in: [repeating(turn + turn + turn.prefix(2))])
        #expect(lines(classes) == [[2...4, 5...7], [2...3, 5...6, 8...9]])
    }
}
