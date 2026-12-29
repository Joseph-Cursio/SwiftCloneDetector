Feature: A baseline file keeps the clones a project has accepted from one run to the next
  --write-baseline writes the clones there are now to a file, and --baseline reads it back and reports only the others.
  The file is meant to be committed, so it has to be one that people can review and that a later run can trust. Which
  changes to the code make a clone new is in fingerprint.feature.

  Background:
    Given the Swift file "Sources/Fee.swift":
      """swift
      func fee(for price: Int) -> Int {
          let base = price * 2
          return log(base, price)
      }
      """
    And the Swift file "Sources/Tax.swift":
      """swift
      func tax(for price: Int) -> Int {
          let base = price * 2
          return log(base, price)
      }
      """

  Rule: A run with the file reports the clones that aren't in it, and counts the ones that are

    Scenario: Nothing new
      When "swift-clone-detector --write-baseline known.json Sources" is run in a terminal
      Then it prints:
        """
        Wrote baseline with 1 clone(s) to known.json.
        """
      When "swift-clone-detector --baseline known.json Sources" is run in a terminal
      Then it prints:
        """
        No Type-1/2 clones found across 2 file(s).
        (1 known clone(s) suppressed by baseline.)
        """

    Scenario: A clone added since
      When "swift-clone-detector --write-baseline known.json Sources" is run in a terminal
      And "Sources/Tax.swift" is changed to:
        """swift
        func tax(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        func total(of prices: [Int]) -> Int {
            prices.filter { $0 > 0 }.map { $0 * 2 }.reduce(0, +)
        }
        func sum(of values: [Int]) -> Int {
            values.filter { $0 > 0 }.map { $0 * 2 }.reduce(0, +)
        }
        """
      And "swift-clone-detector --baseline known.json Sources" is run in a terminal
      Then it prints:
        """

        Clone #1 — 2 instances, 89 nodes (~3 lines):
          Sources/Tax.swift:5-7
          Sources/Tax.swift:8-10

        Found 1 Type-1/2 clone class(es) across 2 file(s); ~3 duplicated line(s).
        (1 known clone(s) suppressed by baseline.)
        """

    # A copy's file is part of what the baseline knows it by, as it is written in the report.
    Scenario: Naming the folder ./Sources instead of Sources makes every clone new
      When "swift-clone-detector --write-baseline known.json Sources" is run in a terminal
      And "swift-clone-detector --baseline known.json ./Sources" is run in a terminal
      Then the exit code is 2

    # The clone was dealt with, and nothing says that the baseline still has it. So when the same code is copied to the
    # same file again, that isn't new. Should a run say which clones in the baseline are gone?
    # https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/57
    @undecided
    Scenario: A clone that is gone stays in the baseline, and is known when it comes back
      When "swift-clone-detector --write-baseline known.json Sources" is run in a terminal
      And "Sources/Tax.swift" is changed to:
        """swift
        struct Tax {}
        """
      And "swift-clone-detector --baseline known.json Sources" is run in a terminal
      Then it prints:
        """
        No Type-1/2 clones found across 2 file(s).
        """
      When "Sources/Tax.swift" is changed to:
        """swift
        func tax(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      And "swift-clone-detector --baseline known.json Sources" is run in a terminal
      Then it prints:
        """
        No Type-1/2 clones found across 2 file(s).
        (1 known clone(s) suppressed by baseline.)
        """

  Rule: The file says what it accepts, so a change to it can be reviewed

    Scenario: Each clone has its files, the number of its copies and its size
      When "swift-clone-detector --write-baseline known.json Sources" is run in a terminal
      Then the baseline file "known.json" holds:
        | key                  | value             |
        | version              | 3                 |
        | clones               | 1 item            |
        | clones.0.files       | 2 items           |
        | clones.0.files.0     | Sources/Fee.swift |
        | clones.0.files.1     | Sources/Tax.swift |
        | clones.0.instances   | 2                 |
        | clones.0.mass        | 63                |
        | clones.0.fingerprint | a558ac00154ef5bd  |

    Scenario: Writing it again leaves out the clones that are gone
      When "swift-clone-detector --write-baseline known.json Sources" is run in a terminal
      And the file "Sources/Tax.swift" is deleted
      And "swift-clone-detector --write-baseline known.json Sources" is run in a terminal
      Then it prints:
        """
        Wrote baseline with 0 clone(s) to known.json.
        """
      And the baseline file "known.json" holds:
        | key    | value   |
        | clones | 0 items |

  Rule: With --cross-project it has only the clones that span projects

    Background:
      Given the Swift file "App1/Fee.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      And the Swift file "App2/Cart.swift":
        """swift
        func total(of prices: [Int]) -> Int {
            prices.filter { $0 > 0 }.map { $0 * 2 }.reduce(0, +)
        }
        func sum(of values: [Int]) -> Int {
            values.filter { $0 > 0 }.map { $0 * 2 }.reduce(0, +)
        }
        """

    Scenario: The clone in one project isn't recorded, and is new once another project has it
      When "swift-clone-detector --cross-project App1 App2 --shared Sources --write-baseline known.json" is run in a terminal
      Then the baseline file "known.json" holds:
        | key              | value             |
        | clones           | 1 item            |
        | clones.0.files   | 3 items           |
        | clones.0.files.0 | App1/Fee.swift    |
        | clones.0.files.1 | Sources/Fee.swift |
        | clones.0.files.2 | Sources/Tax.swift |
      When "swift-clone-detector --cross-project App1 App2 --shared Sources --baseline known.json" is run in a terminal
      Then the exit code is 0
      When "App1/Fee.swift" is changed to:
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        func total(of prices: [Int]) -> Int {
            prices.filter { $0 > 0 }.map { $0 * 2 }.reduce(0, +)
        }
        """
      And "swift-clone-detector --cross-project App1 App2 --shared Sources --baseline known.json" is run in a terminal
      Then it prints:
        """

        HOIST CANDIDATES — duplicated across consumers, extract into Sources:
          #1 — 3 instances, 89 nodes (~3 lines), in App1 + App2
              App1/Fee.swift:5-7
              App2/Cart.swift:1-3
              App2/Cart.swift:4-6

        Found 1 cross-project Type-1/2 clone class(es): 1 to hoist, 0 re-copied from shared.
        (1 known clone(s) suppressed by baseline.)
        """

  Rule: A file that can't be used stops the run, rather than counting as empty

    Scenario: No file by that name
      When "swift-clone-detector --baseline known.json Sources" is run in a terminal
      Then the exit code is 64
      And the error is "could not read baseline file at known.json"

    Scenario: A file that isn't a baseline
      Given the baseline file "known.json":
        """
        <<<<<<< HEAD
        """
      When "swift-clone-detector --baseline known.json Sources" is run in a terminal
      Then the exit code is 64
      And the error is "baseline file at known.json is not a valid baseline"

    # Those versions knew a clone by other things, so their fingerprints mean something else.
    Scenario Outline: A file from an earlier version of the tool
      Given the baseline file "known.json":
        """json
        {"version": <version>, "clones": []}
        """
      When "swift-clone-detector --baseline known.json Sources" is run in a terminal
      Then the exit code is 64
      And the error is "baseline at known.json is version <version>; this tool writes version 3. Regenerate it with --write-baseline."

      Examples:
        | version |
        | 1       |
        | 2       |
