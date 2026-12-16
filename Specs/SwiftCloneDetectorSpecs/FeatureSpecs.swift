//
//  FeatureSpecs.swift
//  SwiftCloneDetectorSpecs
//
//  Runs every scenario in Specs/Features, each as a test case of its own.
//

import Gherkin
import GherkinTesting
import Testing

@Suite("Features")
struct FeatureSpecs {
    /// A file that doesn't parse would otherwise run none of its scenarios, and
    /// read as passing.
    @Test("every feature file parses")
    func everyFeatureFileParses() {
        FeatureFiles.shared.recordErrors()
    }

    /// One scenario. A `@wip` one is expected not to pass yet, and fails once it
    /// does, so the tag comes off.
    @Test("scenario", arguments: FeatureFiles.shared.scenarios)
    func scenario(_ scenario: FeatureScenario) async throws {
        let runner = ScenarioRunner(registry: try CloneSteps.registry()) { CloneWorld() }
        scenario.record(
            await runner.run(scenario.pickle),
            addStepsTo: "Specs/SwiftCloneDetectorSpecs/CloneSteps.swift, and the phrase to Specs/STEPS.md"
        )
    }
}
