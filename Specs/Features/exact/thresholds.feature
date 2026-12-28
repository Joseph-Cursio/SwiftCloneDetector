Feature: A clone has to be large enough to be worth reporting
  --min-mass is the least size of a clone, --min-lines the fewest lines, and --min-distinct-identifiers the fewest
  different names. The size is counted in syntax nodes: every word and symbol of the code is one, and so is every
  expression, statement and list they make up, so a function of seven short lines is about 70.

  Without the options, a clone is at least 20 nodes, over at least 2 lines, and may have any number of names. What is
  measured is the declaration, statement, closure or switch case that is the same, and the largest one is what is
  reported.

  Rule: A clone has to reach each of the three minimums

    # The names are total, of, prices, Int, sum and price.
    Scenario Outline: A function of 69 nodes, 7 lines and 6 names
      Given the Swift file "Cart.swift":
        """swift
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices {
                sum += price
            }
            return sum
        }
        """
      And the Swift file "Order.swift":
        """swift
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices {
                sum += price
            }
            return sum
        }
        """
      When the project is scanned with the options "--min-mass 69 --min-lines 7 --min-distinct-identifiers 6"
      Then the clones reported are:
        | Cart.swift:1-7, Order.swift:1-7 |
      When the project is scanned with the options "<options>"
      Then no clones are reported

      Examples:
        | one too few | options                                                  |
        | nodes       | --min-mass 70 --min-lines 7 --min-distinct-identifiers 6 |
        | lines       | --min-mass 69 --min-lines 8 --min-distinct-identifiers 6 |
        | names       | --min-mass 69 --min-lines 7 --min-distinct-identifiers 7 |

  Rule: --min-mass is the size of the code that is the same

    Scenario: Without the option, 20 nodes are enough and 19 aren't
      Given the Swift file "A.swift":
        """swift
        var name: String {
            title
        }

        let width =
            left + right
        """
      And the Swift file "B.swift":
        """swift
        var name: String {
            title
        }

        let width =
            left + right
        """
      When the project is scanned
      Then the clones reported are:
        | A.swift:1-3, B.swift:1-3 |
      When the project is scanned with the options "--min-mass 19"
      Then the clones reported are:
        | A.swift:1-3, B.swift:1-3 |
        | A.swift:5-6, B.swift:5-6 |
      When the project is scanned with the options "--min-mass 21"
      Then no clones are reported

    Scenario: A loop of 21 nodes isn't made larger by the functions it is in
      Given the Swift file "Cart.swift":
        """swift
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices {
                sum += price
            }
            return sum
        }
        """
      And the Swift file "Report.swift":
        """swift
        func report(_ prices: [Int]) {
            var sum = 10
            for price in prices {
                sum += price
            }
            print(sum)
        }
        """
      When the project is scanned with the options "--min-mass 21"
      Then the clones reported are:
        | Cart.swift:3-5, Report.swift:3-5 |
      When the project is scanned with the options "--min-mass 22"
      Then no clones are reported

    Scenario: A closure passed to two different calls
      Given the Swift file "A.swift":
        """swift
        let total = prices.reduce(0) { sum, price in
            sum + price * quantity
        }
        """
      And the Swift file "B.swift":
        """swift
        show(columns) { sum, price in
            sum + price * quantity
        }
        """
      When the project is scanned
      Then the clones reported are:
        | A.swift:1-3, B.swift:1-3 |

    Scenario: A case copied into another switch
      Given the Swift file "A.swift":
        """swift
        func price(_ size: Size) -> Int {
            switch size {
            case .small:
                return 1
            case .large(let width, let height):
                let area = width * height
                return area * rate
            }
        }
        """
      And the Swift file "B.swift":
        """swift
        func cost(_ size: Size, on day: Day) {
            switch day.next(size) {
            case .large(let width, let height):
                let area = width * height
                return area * rate
            default:
                print(day)
            }
        }
        """
      When the project is scanned
      Then the clones reported are:
        | A.swift:5-7, B.swift:3-5 |

  Rule: --min-lines counts from the first line of code to the last

    Scenario: Comments above the code don't count, and those inside it do, as blank lines do
      Given the Swift file "A.swift":
        """swift
        /// Adds up the prices.
        /// They are in cents.
        func total(of prices: [Int]) -> Int {
            // No tax yet.

            prices.reduce(0, +)
        }
        """
      And the Swift file "B.swift":
        """swift
        /// Adds up the prices.
        /// They are in cents.
        func total(of prices: [Int]) -> Int {
            // No tax yet.

            prices.reduce(0, +)
        }
        """
      When the project is scanned with the options "--min-lines 5"
      Then the clones reported are:
        | A.swift:3-7, B.swift:3-7 |
      When the project is scanned with the options "--min-lines 6"
      Then no clones are reported

    Scenario: Without the option, code on one line isn't reported, whatever its size
      Given the Swift file "A.swift":
        """swift
        func total(of prices: [Int]) -> Int { prices.reduce(0, +) }
        """
      And the Swift file "B.swift":
        """swift
        func total(of prices: [Int]) -> Int { prices.reduce(0, +) }
        """
      When the project is scanned
      Then no clones are reported
      When the project is scanned with the options "--min-lines 1"
      Then the clones reported are:
        | A.swift:1-1, B.swift:1-1 |

    # Spacing doesn't matter to whether code is a copy, but each copy's own lines are counted, so C.swift is left out
    # without a word. Should one copy that is long enough be enough for all of them to be listed?
    # https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/47
    @undecided
    Scenario: A copy written on fewer lines than the minimum is left out of the clone
      Given the Swift file "A.swift":
        """swift
        func total(of prices: [Int]) -> Int {
            prices.reduce(0, +)
        }
        """
      And the Swift file "B.swift":
        """swift
        func total(of prices: [Int]) -> Int {
            prices.reduce(0, +)
        }
        """
      And the Swift file "C.swift":
        """swift
        func total(of prices: [Int]) -> Int { prices.reduce(0, +) }
        """
      When the project is scanned
      Then the clones reported are:
        | A.swift:1-3, B.swift:1-3 |
      When the project is scanned with the options "--min-lines 1"
      Then the clones reported are:
        | A.swift:1-3, B.swift:1-3, C.swift:1-1 |

  Rule: --min-distinct-identifiers counts each name once, whatever the size

    Scenario: A long list with 2 names is left out, and a smaller function with 5 isn't
      Given the Swift file "A.swift":
        """swift
        func sizes() -> [Int] {
            [
                1, 2, 3, 4, 5,
                6, 7, 8, 9, 10
            ]
        }

        func total(of prices: [Int]) -> Int {
            prices.reduce(0, +)
        }
        """
      And the Swift file "B.swift":
        """swift
        func sizes() -> [Int] {
            [
                1, 2, 3, 4, 5,
                6, 7, 8, 9, 10
            ]
        }

        func total(of prices: [Int]) -> Int {
            prices.reduce(0, +)
        }
        """
      When the project is scanned
      Then the clones reported are:
        | A.swift:1-6, B.swift:1-6   |
        | A.swift:8-10, B.swift:8-10 |
      When the project is scanned with the options "--min-distinct-identifiers 3"
      Then the clones reported are:
        | A.swift:8-10, B.swift:8-10 |

    Scenario: Without the option, code with no names is reported
      Given the Swift file "A.swift":
        """swift
        func sizes() -> [Int] {
            return [
                1, 2, 3, 4,
                5, 6, 7, 8
            ]
        }
        """
      And the Swift file "B.swift":
        """swift
        var ports: Set<Int> {
            return [
                1, 2, 3, 4,
                5, 6, 7, 8
            ]
        }
        """
      When the project is scanned
      Then the clones reported are:
        | A.swift:2-5, B.swift:2-5 |
      When the project is scanned with the options "--min-distinct-identifiers 1"
      Then no clones are reported

    # The names are save, log, items and map.
    Scenario: Numbers, strings, keywords and $0 aren't names
      Given the Swift file "A.swift":
        """swift
        func save() {
            log("saved", 1, true)
            items.map { $0 + $1 }
        }
        """
      And the Swift file "B.swift":
        """swift
        func save() {
            log("saved", 1, true)
            items.map { $0 + $1 }
        }
        """
      When the project is scanned with the options "--min-distinct-identifiers 4"
      Then the clones reported are:
        | A.swift:1-4, B.swift:1-4 |
      When the project is scanned with the options "--min-distinct-identifiers 5"
      Then no clones are reported

  Rule: A clone inside a larger one isn't reported again, unless it has a copy outside one

    Background:
      Given the Swift file "Cart.swift":
        """swift
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices {
                sum += price
            }
            return sum
        }
        """
      And the Swift file "Order.swift":
        """swift
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices {
                sum += price
            }
            return sum
        }
        """

    Scenario: The loop of a copied function is part of the function's clone
      When the project is scanned
      Then the clones reported are:
        | Cart.swift:1-7, Order.swift:1-7 |

    Scenario: With the loop in another function too, all of its copies are listed
      Given the Swift file "Report.swift":
        """swift
        func report(_ prices: [Int]) {
            var sum = 10
            for price in prices {
                sum += price
            }
            print(sum)
        }
        """
      When the project is scanned
      Then the clones reported are:
        | Cart.swift:1-7, Order.swift:1-7                   |
        | Cart.swift:3-5, Order.swift:3-5, Report.swift:3-5 |

    # One more copy than in the scenario above, and the loop is no longer reported: each copy is inside a larger clone,
    # but not the same one, so nothing says that the loop is in all four files. Should it be reported?
    # https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/48
    @undecided
    Scenario: A loop that two different clones share isn't reported
      Given the Swift file "Report.swift":
        """swift
        func report(_ prices: [Int]) {
            var sum = 10
            for price in prices {
                sum += price
            }
            print(sum)
        }
        """
      And the Swift file "Invoice.swift":
        """swift
        func report(_ prices: [Int]) {
            var sum = 10
            for price in prices {
                sum += price
            }
            print(sum)
        }
        """
      When the project is scanned
      Then the clones reported are:
        | Invoice.swift:1-7, Report.swift:1-7 |
        | Cart.swift:1-7, Order.swift:1-7     |

    # Outside a type, the function is also a statement of its file. The two statements match, but they are only two of
    # the three copies.
    Scenario: A function with copies both inside and outside a type is one clone
      Given the Swift file "Report.swift":
        """swift
        struct Report {
            func total(of prices: [Int]) -> Int {
                var sum = 0
                for price in prices {
                    sum += price
                }
                return sum
            }
        }
        """
      When the project is scanned
      Then the clones reported are:
        | Cart.swift:1-7, Order.swift:1-7, Report.swift:2-8 |

    Scenario: All the copies are listed though those inside types are in a larger clone
      Given the Swift file "Report.swift":
        """swift
        struct Report {
            func total(of prices: [Int]) -> Int {
                var sum = 0
                for price in prices {
                    sum += price
                }
                return sum
            }
        }
        """
      And the Swift file "Refund.swift":
        """swift
        struct Refund {
            func total(of prices: [Int]) -> Int {
                var sum = 0
                for price in prices {
                    sum += price
                }
                return sum
            }
        }
        """
      When the project is scanned
      Then the clones reported are:
        | Refund.swift:1-9, Report.swift:1-9                                    |
        | Cart.swift:1-7, Order.swift:1-7, Refund.swift:2-8, Report.swift:2-8 |

    Scenario: An if statement copied as a value is one clone
      Given the Swift file "Cart.swift":
        """swift
        func check(_ count: Int) {
            start()
            if count > limit {
                log(count, limit)
                total = count - limit
            } else {
                log(limit)
                total = limit * 2
            }
        }
        """
      And the Swift file "Order.swift":
        """swift
        func order(count: Int, name: String) {
            if count > limit {
                log(count, limit)
                total = count - limit
            } else {
                log(limit)
                total = limit * 2
            }
            stop(name, name)
        }
        """
      And the Swift file "Report.swift":
        """swift
        func report(count: Int) -> Int {
            let value = if count > limit {
                log(count, limit)
                total = count - limit
            } else {
                log(limit)
                total = limit * 2
            }
            return value
        }
        """
      When the project is scanned
      Then the clones reported are:
        | Cart.swift:3-9, Order.swift:2-8, Report.swift:2-8 |
