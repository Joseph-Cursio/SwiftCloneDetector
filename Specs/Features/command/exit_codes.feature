Feature: The exit code says whether there are clones, so a build can fail on them
  A build only sees how a command exits. The exit code is 2 when the report has clones and 0 when it has none. When the
  command can't be carried out it is 64, so most mistakes in a build script don't look like a clean project. One that
  does is a path that doesn't exist beside one that does: see paths.feature.

  Background:
    Given the Swift file "App1/Fee.swift":
      """swift
      func fee(for price: Int) -> Int {
          let base = price * 2
          return log(base, price)
      }
      """
    And the Swift file "App1/Model.swift":
      """swift
      struct Model {}
      """
    And the Swift file "App2/Tax.swift":
      """swift
      func tax(for price: Int) -> Int {
          let base = price * 2
          return log(base, price)
      }
      """

  Rule: It is 2 if any clone is reported and 0 if none is, in every format

    Scenario Outline: With and without a clone
      When "swift-clone-detector <options> <paths>" is run in a terminal
      Then the exit code is <code>

      # App1 has no clone of its own.
      Examples:
        | options         | paths     | code |
        |                 | App1 App2 | 2    |
        | --format json   | App1 App2 | 2    |
        | --format sarif  | App1 App2 | 2    |
        | --all           | App1 App2 | 2    |
        |                 | App1      | 0    |
        | --format json   | App1      | 0    |
        | --format sarif  | App1      | 0    |
        | --all           | App1      | 0    |
        | --min-mass 1000 | App1 App2 | 0    |

    Scenario: With --cross-project, only a clone that spans projects counts
      When "swift-clone-detector --cross-project App1 App2" is run in a terminal
      Then the exit code is 2
      When "App2/Tax.swift" is renamed to "App1/Tax.swift"
      And "swift-clone-detector App1" is run in a terminal
      Then the exit code is 2
      When "swift-clone-detector --cross-project App1 App2" is run in a terminal
      Then the exit code is 0

  Rule: With a baseline, only a clone it doesn't have counts

    Scenario: Recording the clones there are, then adding one
      When "swift-clone-detector --write-baseline known.json App1 App2" is run in a terminal
      Then the exit code is 0
      When "swift-clone-detector --baseline known.json App1 App2" is run in a terminal
      Then the exit code is 0
      When "App1/Model.swift" is changed to:
        """swift
        struct Model {
            func total(of prices: [Int]) -> Int {
                prices.filter { $0 > 0 }.map { $0 * 2 }.reduce(0, +)
            }
            func sum(of values: [Int]) -> Int {
                values.filter { $0 > 0 }.map { $0 * 2 }.reduce(0, +)
            }
        }
        """
      And "swift-clone-detector --baseline known.json App1 App2" is run in a terminal
      Then the exit code is 2

  Rule: It is 64 if the command can't be carried out, and the error says why

    Scenario Outline: A command that is refused
      When "swift-clone-detector <arguments>" is run in a terminal
      Then the exit code is 64
      And the error is "<error>"

      Examples:
        | arguments            | error                                                                                          |
        | --type4 App1         | Unknown option '--type4'. Did you mean '--type1'?                                              |
        | --min-mass many App1 | The value 'many' is invalid for '--min-mass <min-mass>'                                        |
        | --min-mass 0 App1    | --min-mass must be at least 1.                                                                 |
        | --similarity 85 App1 | --similarity must be within 0.0...1.0.                                                         |
        | Nowhere              | no .swift files found                                                                          |
        | --cross-project App1 | --cross-project needs at least two project roots (pass consumer paths and optionally --shared) |
        | --baseline old App1  | could not read baseline file at old                                                            |
