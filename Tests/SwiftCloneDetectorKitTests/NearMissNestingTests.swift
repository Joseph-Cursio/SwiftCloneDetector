//
//  NearMissNestingTests.swift
//  SwiftCloneDetectorKitTests
//
//  Which of two nested fragments a near copy of both is paired with.
//

@testable import SwiftCloneDetectorKit
import Testing

@Suite("Near-miss clones of nested code")
struct NearMissNestingTests {
    // Scores: the two `do` statements 0.82; the `for` 0.82 or more with each of them;
    // the `do` in it 0.86 with `shorter`, but only 0.796 with `longer`.
    private let longer = """
    do {
        let cache = parse(name.price, "order")
        if state == 39 {
            view.wait("view", total.data)
        }
        order = [queue + name, view.index]
        let count = path
        name = data
        buffer.parse(url + model.notify(for: view), user)
    } catch {
        let data = log
        let buffer = token
    }
    """
    private let shorter = """
    do {
        let cache = parse(name.price, "order")
        order = [queue + name, view.index]
        store.append(total.check(for: data.render(for: user)), buffer.remove(for: cache))
        buffer.parse(url + model.notify(for: view), user)
    } catch {
        let data = log
        let buffer = token
    }
    """
    private let looped = """
    for price in load(store, name) {
        do {
            let cache = parse(name.price, "order")
            order = [queue + name, view.index]
            let count = path
            buffer.parse(url + model.notify(for: view), user)
        } catch {
            let data = log
        }
    }
    """

    /// The first lines of the copies of each clone found.
    private func startLines(similarity: Double) -> [[String]] {
        let sources = [("Longer", longer), ("Looped", looped), ("Shorter", shorter)]
            .map { SourceInput(path: $0.0, text: $0.1) }
        return NearMissFinder(similarityThreshold: similarity).find(in: sources).map { clone in
            clone.instances.map { "\($0.path):\($0.startLine)" }.sorted()
        }
    }

    @Test("a statement stands for the one around it when it is near to every copy")
    func innerFits() {
        #expect(startLines(similarity: 0.75) == [["Longer:1", "Looped:2", "Shorter:1"]])
    }

    @Test("the statement around it is kept when the inner one is near to only some of them")
    func innerFitsOnlySome() {
        #expect(startLines(similarity: 0.8) == [["Longer:1", "Looped:1", "Shorter:1"]])
    }
}
