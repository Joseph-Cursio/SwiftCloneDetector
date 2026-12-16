Feature: A baseline knows a clone by its shape, not by where it is
  --write-baseline records the clones a project already has, and a run with --baseline reports only the others. A clone
  is known by a fingerprint of its size in syntax nodes (its mass), how many copies there are, the files they are in
  and, for a near-miss clone, how similar they are. Line numbers are left out, so it stays known as the code around it
  moves.

  Rule: The fingerprint is the mass, the number of copies, their files and the similarity

    Scenario: What makes an exact clone new
      Given the baseline records the clone:
        | instances                    | mass | similarity |
        | A.swift:10-20, B.swift:30-40 | 100  |            |
      Then the baseline knows these clones:
        | instances                                     | mass | similarity | known |
        | A.swift:10-20, B.swift:30-40                  | 100  |            | yes   |
        | A.swift:110-120, B.swift:1-11                 | 100  |            | yes   |
        | B.swift:30-40, A.swift:10-20                  | 100  |            | yes   |
        | A.swift:10-20, B.swift:30-40                  | 101  |            | no    |
        | A.swift:10-20, B.swift:30-40, B.swift:50-60   | 100  |            | no    |
        | A.swift:10-20, C.swift:30-40                  | 100  |            | no    |
        | A.swift:10-20, Sub/B.swift:30-40              | 100  |            | no    |
        | A.swift:10-20, B.swift:30-40                  | 100  | 1.0        | no    |

    Scenario: A near-miss clone's similarity counts to the nearest percent
      Given the baseline records the clone:
        | instances                  | mass | similarity |
        | A.swift:1-10, B.swift:1-12 | 100  | 0.87       |
      Then the baseline knows these clones:
        | instances                  | mass | similarity | known |
        | A.swift:1-10, B.swift:1-12 | 100  | 0.874      | yes   |
        | A.swift:1-10, B.swift:1-12 | 100  | 0.866      | yes   |
        | A.swift:1-10, B.swift:1-12 | 100  | 0.876      | no    |
        | A.swift:1-10, B.swift:1-12 | 100  | 0.864      | no    |

    # The README says the set of files. A file counts once for each copy in it, so with three copies in two files it
    # matters which file has two.
    @undecided
    Scenario: A copy moving between two files that both have one already is new
      Given the baseline records the clone:
        | instances                                | mass | similarity |
        | A.swift:1-5, A.swift:11-15, B.swift:1-5  | 100  |            |
      Then the baseline knows these clones:
        | instances                                | mass | similarity | known |
        | A.swift:1-5, A.swift:11-15, B.swift:1-5  | 100  |            | yes   |
        | A.swift:1-5, B.swift:1-5, B.swift:11-15  | 100  |            | no    |

  Rule: An edit that keeps the shape keeps the clone known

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

    Scenario: Renaming a file makes it new
      When "Order.swift" is renamed to "Purchase.swift"
      And the project is scanned against the baseline
      Then the clones reported are:
        | Cart.swift:1-7, Purchase.swift:1-7 |
      And the number of clones the baseline suppresses is 0

    # What the fingerprint leaves out: the code itself. The README lists what it has, but not this.
    @undecided
    Scenario: Other code of the same size, copied in the same files, counts as known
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
      Then no clones are reported
      And the number of clones the baseline suppresses is 1
