Feature: Naming several passes runs them all, and a weaker finding never hides a stronger one
  There are three passes, and each finds clones the others can't. The exact pass, which --type1 and --type2 name,
  matches whole declarations, statements, closures and switch cases. --sequence matches runs of statements or members.
  --type3 matches copies that have since changed a little. --all runs all three.

  The results make one report, the largest clone first. A clone inside a larger one is left out, unless it says
  something stronger. An exact clone is the strongest finding, then a sequence, then a near miss.

  Rule: The passes that run are the ones named, or the exact pass if none is

    Each pair of files here has a clone that only one of the passes finds.

    Background:
      Given the Swift file "Cart.swift":
        """swift
        func total(of prices: [Int]) -> Int {
            prices.filter { $0 > 0 }.map { $0 * 2 }.reduce(0, +)
        }
        """
      And the Swift file "Order.swift":
        """swift
        func total(of prices: [Int]) -> Int {
            prices.filter { $0 > 0 }.map { $0 * 2 }.reduce(0, +)
        }
        """
      And the Swift file "Fee.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      And the Swift file "Tax.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            check(base)
            return log(base, price)
        }
        """
      And the Swift file "Account.swift":
        """swift
        struct Account {
            let name: String
            let email: String
            var age = 0
        }
        """
      And the Swift file "Session.swift":
        """swift
        final class Session {
            let name: String
            let email: String
            func close() {}
        }
        """

    Scenario Outline: One pass
      When the project is scanned with the options "<options>"
      Then the passes that found the clones are:
        | pass   | instances   |
        | <pass> | <instances> |

      # The first row has no options. --near is another name for --type3.
      Examples:
        | options    | pass      | instances                            |
        |            | exact     | Cart.swift:1-3, Order.swift:1-3      |
        | --type1    | exact     | Cart.swift:1-3, Order.swift:1-3      |
        | --type2    | exact     | Cart.swift:1-3, Order.swift:1-3      |
        | --type3    | near-miss | Fee.swift:1-4, Tax.swift:1-5         |
        | --near     | near-miss | Fee.swift:1-4, Tax.swift:1-5         |
        | --sequence | sequence  | Account.swift:2-3, Session.swift:2-3 |

    Scenario Outline: The exact pass and another
      When the project is scanned with the options "<options>"
      Then the passes that found the clones are:
        | pass   | instances                       |
        | exact  | Cart.swift:1-3, Order.swift:1-3 |
        | <pass> | <instances>                     |

      Examples:
        | options            | pass      | instances                            |
        | --type1 --type3    | near-miss | Fee.swift:1-4, Tax.swift:1-5         |
        | --type2 --type3    | near-miss | Fee.swift:1-4, Tax.swift:1-5         |
        | --type2 --sequence | sequence  | Account.swift:2-3, Session.swift:2-3 |

    Scenario: The other two, which leave the exact pass out
      When the project is scanned with the options "--type3 --sequence"
      Then the passes that found the clones are:
        | pass      | instances                            |
        | near-miss | Fee.swift:1-4, Tax.swift:1-5         |
        | sequence  | Account.swift:2-3, Session.swift:2-3 |

    Scenario Outline: Every pass
      When the project is scanned with the options "<options>"
      Then the passes that found the clones are:
        | pass      | instances                            |
        | exact     | Cart.swift:1-3, Order.swift:1-3      |
        | near-miss | Fee.swift:1-4, Tax.swift:1-5         |
        | sequence  | Account.swift:2-3, Session.swift:2-3 |

      Examples:
        | options                    |
        | --all                      |
        | --type2 --type3 --sequence |

  Rule: --type1 wins over --type2, and holds for sequences but not for near misses

    Scenario: A renamed copy, with both options
      Given the Swift file "Fee.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      And the Swift file "Tax.swift":
        """swift
        func tax(for price: Int) -> Int {
            let share = price * 2
            return log(share, price)
        }
        """
      When the project is scanned with the options "--type2"
      Then the clones reported are:
        | Fee.swift:1-4, Tax.swift:1-4 |
      When the project is scanned with the options "--type1 --type2"
      Then no clones are reported
      When the project is scanned with the options "--all --type1"
      Then no clones are reported

    Scenario: A run of members with one renamed
      Given the Swift file "Account.swift":
        """swift
        struct Account {
            let name: String
            let email: String
            let phone: String
        }
        """
      And the Swift file "Session.swift":
        """swift
        final class Session {
            let name: String
            let address: String
            let phone: String
        }
        """
      When the project is scanned with the options "--sequence"
      Then the clones reported are:
        | Account.swift:2-4, Session.swift:2-4 |
      When the project is scanned with the options "--sequence --type1"
      Then no clones are reported

    # The help says --type1 is to "Match exact clones only", but it changes nothing for --type3. So a renamed copy isn't
    # reported until it has another change as well. Should --type3 tell names apart under --type1?
    # https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/53
    @undecided
    Scenario: A renamed copy is reported under --type1 --type3 once a statement is added to it
      Given the Swift file "Fee.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      And the Swift file "Tax.swift":
        """swift
        func tax(for price: Int) -> Int {
            let share = price * 2
            return log(share, price)
        }
        """
      When the project is scanned with the options "--type1 --type3"
      Then no clones are reported
      When "Tax.swift" is changed to:
        """swift
        func tax(for price: Int) -> Int {
            let share = price * 2
            check(share)
            return log(share, price)
        }
        """
      And the project is scanned with the options "--type1 --type3"
      Then the passes that found the clones are:
        | pass      | instances                    |
        | near-miss | Fee.swift:1-4, Tax.swift:1-5 |

  Rule: A clone inside a larger one is left out, unless it is the stronger finding

    Scenario: A stronger finding is reported beside the weaker one it is inside
      Given the Swift file "Load.swift":
        """swift
        func load(from url: URL) throws -> User {
            let data = try Data(contentsOf: url)
            guard !data.isEmpty else {
                throw LoadError.empty
            }
            return try decoder.decode(User.self, from: data)
        }
        """
      And the Swift file "Reload.swift":
        """swift
        func load(from url: URL) throws -> User {
            let data = try Data(contentsOf: url)
            log(url)
            guard !data.isEmpty else {
                throw LoadError.empty
            }
            return try decoder.decode(User.self, from: data)
        }
        """
      When the project is scanned with the options "--all"
      Then the passes that found the clones are:
        | pass      | instances                        |
        | near-miss | Load.swift:1-7, Reload.swift:1-8 |
        | sequence  | Load.swift:3-6, Reload.swift:4-7 |
        | exact     | Load.swift:3-5, Reload.swift:4-6 |

    # The two methods are near misses of each other, and both files have both.
    Scenario: A near miss inside a sequence
      Given the Swift file "Cart.swift":
        """swift
        struct Cart {
            func add(_ item: Item) {
                items.append(item)
                total += item.price
            }
            func add(gift item: Item) {
                items.append(item)
                total += item.price
                wrap(item)
            }
        }
        """
      And the Swift file "Order.swift":
        """swift
        final class Order {
            let id: Int
            func add(_ item: Item) {
                items.append(item)
                total += item.price
            }
            func add(gift item: Item) {
                items.append(item)
                total += item.price
                wrap(item)
            }
        }
        """
      When the project is scanned with the options "--type3"
      Then the passes that found the clones are:
        | pass      | instances                                                          |
        | near-miss | Cart.swift:2-5, Cart.swift:6-10, Order.swift:3-6, Order.swift:7-11 |
      When the project is scanned with the options "--type3 --sequence"
      Then the passes that found the clones are:
        | pass     | instances                         |
        | sequence | Cart.swift:2-10, Order.swift:3-11 |

    # As a function, the one in Cart.swift is an exact copy of Order.swift's, and a near copy of the other two. The
    # exact clones are no smaller than the near-miss one, and together have all of its copies, but neither says that
    # the four are alike.
    Scenario: Exact clones of two copies each don't hide that all four are near copies
      Given the Swift file "Cart.swift":
        """swift
        struct Cart {
            let title: String
            let id: Int
            let owner: String
            let isPaid: Bool
            let colors: [Color]

            func total(of prices: [Int]) -> Int {
                var sum = 0
                for price in prices {
                    sum += price
                }
                log(sum)
                show(sum, prices)
                return sum
            }
        }
        """
      And the Swift file "Order.swift":
        """swift
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices {
                sum += price
            }
            log(sum)
            show(sum, prices)
            return sum
        }
        """
      And the Swift file "Refund.swift":
        """swift
        struct Refund {
            let names: [String: Int]
            var isEmpty = true

            func total(of prices: [Int]) -> Int {
                var sum = 0
                for price in prices {
                    sum += price
                }
                log(sum)
                return sum
            }
        }
        """
      And the Swift file "Report.swift":
        """swift
        struct Report {
            let names: [String: Int]
            var isEmpty = true

            func total(of prices: [Int]) -> Int {
                var sum = 0
                for price in prices {
                    sum += price
                }
                log(sum)
                return sum
            }
        }
        """
      When the project is scanned with the options "--all"
      Then the passes that found the clones are:
        | pass      | instances                                                              |
        | exact     | Refund.swift:1-13, Report.swift:1-13                                   |
        | near-miss | Cart.swift:8-16, Order.swift:1-9, Refund.swift:5-12, Report.swift:5-12 |
        | exact     | Cart.swift:8-16, Order.swift:1-9                                       |

  Rule: A clone is left out only if every copy of it is inside a clone that is reported

    Background:
      Given the Swift file "Badge.swift":
        """swift
        func makeLabel(for title: String) -> Label {
            let label = Label(text: title)
            label.font = .bold
            label.color = .red
            return label
        }
        """
      And the Swift file "Button.swift":
        """swift
        func makeLabel(for title: String) -> Label {
            let label = Label(text: title)
            label.font = .bold
            label.color = .red
            return label
        }
        """

    Scenario: The statements of a function that is a clone itself
      When the project is scanned with the options "--sequence"
      Then the passes that found the clones are:
        | pass     | instances                         |
        | sequence | Badge.swift:2-5, Button.swift:2-5 |
      When the project is scanned with the options "--all"
      Then the passes that found the clones are:
        | pass  | instances                         |
        | exact | Badge.swift:1-6, Button.swift:1-6 |

    Scenario: With a copy of some of them elsewhere, every copy is listed
      Given the Swift file "Header.swift":
        """swift
        func showHeader(titled title: String, in view: View) {
            let label = Label(text: title)
            label.font = .bold
            label.color = .red
            for item in view.items where item.isOld {
                item.remove()
            }
            view.add(label)
        }
        """
      When the project is scanned with the options "--all"
      Then the passes that found the clones are:
        | pass     | instances                                           |
        | exact    | Badge.swift:1-6, Button.swift:1-6                   |
        | sequence | Badge.swift:2-4, Button.swift:2-4, Header.swift:2-4 |

    # All four files have the three lines the scenario above reports, and nothing says that the two pairs share them.
    # Should a clone be left out when its copies are inside different ones?
    # https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/48
    @undecided
    Scenario: With that function copied too, what the two pairs share isn't reported
      Given the Swift file "Footer.swift":
        """swift
        func showHeader(titled title: String, in view: View) {
            let label = Label(text: title)
            label.font = .bold
            label.color = .red
            for item in view.items where item.isOld {
                item.remove()
            }
            view.add(label)
        }
        """
      And the Swift file "Header.swift":
        """swift
        func showHeader(titled title: String, in view: View) {
            let label = Label(text: title)
            label.font = .bold
            label.color = .red
            for item in view.items where item.isOld {
                item.remove()
            }
            view.add(label)
        }
        """
      When the project is scanned with the options "--all"
      Then the passes that found the clones are:
        | pass  | instances                          |
        | exact | Footer.swift:1-9, Header.swift:1-9 |
        | exact | Badge.swift:1-6, Button.swift:1-6  |

  Rule: A report from several passes says which one found each clone

    Background:
      Given the Swift file "Load.swift":
        """swift
        func load(from url: URL) throws -> User {
            let data = try Data(contentsOf: url)
            guard !data.isEmpty else {
                throw LoadError.empty
            }
            return try decoder.decode(User.self, from: data)
        }
        """
      And the Swift file "Reload.swift":
        """swift
        func load(from url: URL) throws -> User {
            let data = try Data(contentsOf: url)
            log(url)
            guard !data.isEmpty else {
                throw LoadError.empty
            }
            return try decoder.decode(User.self, from: data)
        }
        """

    Scenario: The JSON report gives each clone's pass
      When the project is scanned with the options "--all --format json"
      Then the JSON report's clones are:
        | pass      | instances                        |
        | near-miss | Load.swift:1-7, Reload.swift:1-8 |
        | sequence  | Load.swift:3-6, Reload.swift:4-7 |
        | exact     | Load.swift:3-5, Reload.swift:4-6 |

    Scenario Outline: The SARIF report of one pass files its clones under that pass's rule
      When the project is scanned with the options "<options> --format sarif"
      Then the SARIF report's clones are:
        | rule   | instances   |
        | <rule> | <instances> |

      Examples:
        | options    | rule                  | instances                        |
        | --type2    | type1-2-clone         | Load.swift:3-5, Reload.swift:4-6 |
        | --sequence | type1-2-clone         | Load.swift:3-6, Reload.swift:4-7 |
        | --type3    | type3-near-miss-clone | Load.swift:1-7, Reload.swift:1-8 |

    # A sequence clone is a run of exact copies, so it has their rule. Its message ends with "[sequence]".
    Scenario: The SARIF report of several passes files each clone under its own pass's rule
      When the project is scanned with the options "--all --format sarif"
      Then the SARIF report's clones are:
        | rule                  | instances                        |
        | type3-near-miss-clone | Load.swift:1-7, Reload.swift:1-8 |
        | type1-2-clone         | Load.swift:3-6, Reload.swift:4-7 |
        | type1-2-clone         | Load.swift:3-5, Reload.swift:4-6 |
