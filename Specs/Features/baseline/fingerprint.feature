Feature: A baseline knows a clone by its code, not by where it is
  --write-baseline records the clones a project already has, and a run with --baseline reports only the others. A clone
  is known by a fingerprint of its code, its size in syntax nodes (its mass) and the file each copy is in. Line numbers
  are left out, so it stays known as the code around it moves. The similarity of a near-miss clone is left out too.
  Of the code, the values of numbers and strings are left out, and names count only by which of them are the same.

  Rule: The fingerprint is the mass, the code and the file of each copy

    Scenario: What makes an exact clone new
      Given the baseline records the clone:
        | instances                    | mass | code | similarity |
        | A.swift:10-20, B.swift:30-40 | 100  | sum  |            |
      Then the baseline knows these clones:
        | instances                                     | mass | code    | similarity | known |
        | A.swift:10-20, B.swift:30-40                  | 100  | sum     |            | yes   |
        | A.swift:110-120, B.swift:1-11                 | 100  | sum     |            | yes   |
        | B.swift:30-40, A.swift:10-20                  | 100  | sum     |            | yes   |
        | A.swift:10-20, B.swift:30-40                  | 100  | product |            | no    |
        | A.swift:10-20, B.swift:30-40                  | 101  | sum     |            | no    |
        | A.swift:10-20, B.swift:30-40, B.swift:50-60   | 100  | sum     |            | no    |
        | A.swift:10-20, A.swift:30-40                  | 100  | sum     |            | no    |
        | A.swift:10-20, C.swift:30-40                  | 100  | sum     |            | no    |
        | A.swift:10-20, Sub/B.swift:30-40              | 100  | sum     |            | no    |

    Scenario: How similar the copies of a near-miss clone are doesn't count
      Given the baseline records the clone:
        | instances                  | mass | code         | similarity |
        | A.swift:1-10, B.swift:1-12 | 100  | sum, product | 0.87       |
      Then the baseline knows these clones:
        | instances                  | mass | code         | similarity | known |
        | A.swift:1-10, B.swift:1-12 | 100  | sum, product | 0.88       | yes   |
        | A.swift:1-10, B.swift:1-12 | 100  | sum, product | 0.95       | yes   |

    # The similarity counts each construct by how rare it is in all the files scanned, so another file can change it.
    Scenario: A near-miss clone stays known when an unrelated file changes only its similarity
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
      And the project's clones are recorded as the baseline with the options "--type3"
      When the project is scanned against the baseline with the options "--type3"
      Then no clones are reported
      Given the Swift file "Rules.swift":
        """swift
        struct Rules {
            func check(_ order: Order) -> Bool {
                guard order.isPaid else { return false }
                guard order.isOpen else { return false }
                guard order.hasItems else { return false }
                return true
            }
        }
        """
      When the project is scanned against the baseline with the options "--type3"
      Then no clones are reported
      And the number of clones the baseline suppresses is 1

    # The similarity also decides which copies are reported together, so another file can still take one out of a clone.
    # Should it be able to make the build fail?
    # https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/56
    @undecided
    Scenario: Adding an unrelated file can take a copy out of a near-miss clone, which makes it new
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
      And the Swift file "Refresh.swift":
        """swift
        func load(from url: URL) throws -> User {
            let data = try Data(contentsOf: url)
            log(url)
            log(url)
            log(url)
            guard !data.isEmpty else {
                throw LoadError.empty
            }
            return try decoder.decode(User.self, from: data)
        }
        """
      And the project's clones are recorded as the baseline with the options "--type3"
      When the project is scanned against the baseline with the options "--type3"
      Then no clones are reported
      Given the Swift file "Rules.swift":
        """swift
        struct Rules {
            func check(_ order: Order) -> Bool {
                guard order.isPaid else { return false }
                guard order.isOpen else { return false }
                guard order.hasItems else { return false }
                return true
            }
        }
        """
      When the project is scanned against the baseline with the options "--type3"
      Then the clones reported are:
        | Refresh.swift:1-10, Reload.swift:1-8 |

    Scenario: The code of every copy of a near-miss clone counts
      Given the baseline records the clone:
        | instances                  | mass | code         | similarity |
        | A.swift:1-10, B.swift:1-12 | 100  | sum, product | 0.87       |
      Then the baseline knows these clones:
        | instances                  | mass | code         | similarity | known |
        | B.swift:1-12, A.swift:1-10 | 100  | product, sum | 0.87       | yes   |
        | A.swift:1-10, B.swift:1-12 | 100  | sum, average | 0.87       | no    |
        | A.swift:1-10, B.swift:1-12 | 100  | average, sum | 0.87       | no    |

    # A file counts once for each copy in it. A copy made in another file is new, and so it is if that file has one
    # already.
    Scenario: A copy moving between two files that both have one already is new
      Given the baseline records the clone:
        | instances                                | mass | code | similarity |
        | A.swift:1-5, A.swift:11-15, B.swift:1-5  | 100  | sum  |            |
      Then the baseline knows these clones:
        | instances                                | mass | code | similarity | known |
        | A.swift:1-5, A.swift:11-15, B.swift:1-5  | 100  | sum  |            | yes   |
        | A.swift:1-5, B.swift:1-5, B.swift:11-15  | 100  | sum  |            | no    |

  Rule: An edit that changes only names, literals or places keeps the clone known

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
      And the project's clones are recorded as the baseline

    Scenario: Nothing changed
      When the project is scanned against the baseline
      Then no clones are reported
      And the number of clones the baseline suppresses is 1

    Scenario: Code added above moves a copy down
      When "Cart.swift" is changed to:
        """swift
        let currency = "EUR"

        // The total of a cart.
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices {
                sum += price
            }
            return sum
        }
        """
      And the project is scanned against the baseline
      Then no clones are reported
      And the number of clones the baseline suppresses is 1

    Scenario: Names changed in one copy
      When "Cart.swift" is changed to:
        """swift
        func cost(of items: [Int]) -> Int {
            var all = 0
            for item in items {
                all += item
            }
            return all
        }
        """
      And the project is scanned against the baseline
      Then no clones are reported
      And the number of clones the baseline suppresses is 1

    Scenario: Names and numbers changed in both copies
      When "Cart.swift" is changed to:
        """swift
        func cost(of items: [Int]) -> Int {
            var all = 10
            for item in items {
                all += item
            }
            return all
        }
        """
      And "Order.swift" is changed to:
        """swift
        func cost(of items: [Int]) -> Int {
            var all = 10
            for item in items {
                all += item
            }
            return all
        }
        """
      And the project is scanned against the baseline
      Then no clones are reported
      And the number of clones the baseline suppresses is 1

    Scenario: A statement added to both copies makes it new
      When "Cart.swift" is changed to:
        """swift
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices {
                sum += price
            }
            log(sum)
            return sum
        }
        """
      And "Order.swift" is changed to:
        """swift
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices {
                sum += price
            }
            log(sum)
            return sum
        }
        """
      And the project is scanned against the baseline
      Then the clones reported are:
        | Cart.swift:1-8, Order.swift:1-8 |
      And the number of clones the baseline suppresses is 0

    Scenario: A third copy makes it new, with every copy reported
      Given the Swift file "Refund.swift":
        """swift
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices {
                sum += price
            }
            return sum
        }
        """
      When the project is scanned against the baseline
      Then the clones reported are:
        | Cart.swift:1-7, Order.swift:1-7, Refund.swift:1-7 |
      And the number of clones the baseline suppresses is 0

    Scenario: A copy removed makes it new, as it is with one more
      Given the Swift file "Refund.swift":
        """swift
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices {
                sum += price
            }
            return sum
        }
        """
      And the project's clones are recorded as the baseline
      When "Refund.swift" is changed to:
        """swift
        struct Refund {}
        """
      And the project is scanned against the baseline
      Then the clones reported are:
        | Cart.swift:1-7, Order.swift:1-7 |
      And the number of clones the baseline suppresses is 0

    Scenario: Renaming a file makes it new
      When "Order.swift" is renamed to "Purchase.swift"
      And the project is scanned against the baseline
      Then the clones reported are:
        | Cart.swift:1-7, Purchase.swift:1-7 |
      And the number of clones the baseline suppresses is 0

    # Every name and number is as it was, but the last line returns another one of them.
    Scenario: Another variable in the same place makes it new
      When "Cart.swift" is changed to:
        """swift
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices {
                sum += price
            }
            return prices
        }
        """
      And "Order.swift" is changed to:
        """swift
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices {
                sum += price
            }
            return prices
        }
        """
      And the project is scanned against the baseline
      Then the clones reported are:
        | Cart.swift:1-7, Order.swift:1-7 |
      And the number of clones the baseline suppresses is 0

    # Only the operator is another one, so the size is the same.
    Scenario: Other code of the same size, copied in the same files, is new
      When "Cart.swift" is changed to:
        """swift
        func longest(of names: [Text]) -> Text {
            var best = 1
            for name in names {
                best -= name
            }
            return best
        }
        """
      And "Order.swift" is changed to:
        """swift
        func longest(of names: [Text]) -> Text {
            var best = 1
            for name in names {
                best -= name
            }
            return best
        }
        """
      And the project is scanned against the baseline
      Then the clones reported are:
        | Cart.swift:1-7, Order.swift:1-7 |
      And the number of clones the baseline suppresses is 0

  Rule: Of clones with one fingerprint, no more are known than were recorded

    With --type1, code that is copied by other names is another clone, but its fingerprint is the same. With --sequence,
    so are two runs of the same statements that share too few names to be one clone.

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

    # Nothing says which of the two was recorded.
    Scenario: When there are more, all of them are reported
      Given the project's clones are recorded as the baseline with the options "--type1"
      When "Cart.swift" is changed to:
        """swift
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices {
                sum += price
            }
            return sum
        }

        func weight(of parcels: [Int]) -> Int {
            var load = 0
            for parcel in parcels {
                load += parcel
            }
            return load
        }
        """
      And "Order.swift" is changed to:
        """swift
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices {
                sum += price
            }
            return sum
        }

        func weight(of parcels: [Int]) -> Int {
            var load = 0
            for parcel in parcels {
                load += parcel
            }
            return load
        }
        """
      And the project is scanned against the baseline with the options "--type1"
      Then the clones reported are:
        | Cart.swift:1-7, Order.swift:1-7   |
        | Cart.swift:9-15, Order.swift:9-15 |
      And the number of clones the baseline suppresses is 0

    Scenario: When there are as many or fewer, all of them are known
      Given "Cart.swift" is changed to:
        """swift
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices {
                sum += price
            }
            return sum
        }

        func weight(of parcels: [Int]) -> Int {
            var load = 0
            for parcel in parcels {
                load += parcel
            }
            return load
        }
        """
      And "Order.swift" is changed to:
        """swift
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices {
                sum += price
            }
            return sum
        }

        func weight(of parcels: [Int]) -> Int {
            var load = 0
            for parcel in parcels {
                load += parcel
            }
            return load
        }
        """
      And the project's clones are recorded as the baseline with the options "--type1"
      When the project is scanned against the baseline with the options "--type1"
      Then no clones are reported
      And the number of clones the baseline suppresses is 2
      When "Cart.swift" is changed to:
        """swift
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices {
                sum += price
            }
            return sum
        }
        """
      And the project is scanned against the baseline with the options "--type1"
      Then no clones are reported
      And the number of clones the baseline suppresses is 1
