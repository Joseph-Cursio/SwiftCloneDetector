Feature: Type-1 matches exact copies, and Type-2 renamed ones too
  Two pieces of code are an exact clone when they have the same structure and the same words. --type1 compares the
  words as they are written. --type2, the default, lets names, numbers and strings
  differ, if they are renamed consistently.

  Every scenario uses the default thresholds: a clone is at least 20 syntax nodes, over at least 2 lines. A clone is
  written as the files and lines its copies are at. What is compared is one declaration, statement, closure or switch
  case at a time: a run of statements that is only part of a body is for --sequence.

  Rule: Spacing and comments never matter

    Scenario: A copy with other comments, indentation and blank lines is a Type-1 clone
      Given the Swift file "A.swift":
        """swift
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices {
                sum += price
            }
            return sum
        }
        """
      And the Swift file "B.swift":
        """swift
        func total(of prices: [Int]) -> Int {
          var sum = 0 // in cents

          // Add them up.
          for price in prices { sum += price }
          return sum
        }
        """
      When the project is scanned with the options "--type1"
      Then the clones reported are:
        | A.swift:1-7, B.swift:1-7 |

  Rule: Type-2 lets names, numbers and strings differ, and Type-1 doesn't

    Scenario Outline: A copy with something renamed
      Given the Swift file "A.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            let label = "fee"
            return log(base, label)
        }
        """
      And the Swift file "B.swift":
        """swift
        func <function>(for price: <type>) -> <type> {
            let <local> = price * <number>
            let label = "<text>"
            return log(<local>, label)
        }
        """
      When the project is scanned with the options "--type1"
      Then no clones are reported
      When the project is scanned with the options "--type2"
      Then the clones reported are:
        | A.swift:1-5, B.swift:1-5 |

      Examples:
        | renamed          | function | type   | local  | number | text |
        | the function     | charge   | Int    | base   | 2      | fee  |
        | a type           | fee      | Double | base   | 2      | fee  |
        | a local          | fee      | Int    | amount | 2      | fee  |
        | a number         | fee      | Int    | base   | 99     | fee  |
        | a string         | fee      | Int    | base   | 2      | tax  |
        | all of them      | charge   | Double | amount | 99     | tax  |

    Scenario: With neither option, Type-2 is what runs
      Given the Swift file "A.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      And the Swift file "B.swift":
        """swift
        func tax(on amount: Int) -> Int {
            let share = amount * 7
            return log(share, amount)
        }
        """
      When the project is scanned
      Then the clones reported are:
        | A.swift:1-4, B.swift:1-4 |

    # true and false are keywords to the parser, and 2 and 2.5 are literals of different kinds.
    Scenario Outline: Type-2 still tells operators, keywords and kinds of literal apart
      Given the Swift file "A.swift":
        """swift
        func fee(for price: Double) -> Double {
            let base = price * 2
            return log(base, true)
        }
        """
      And the Swift file "B.swift":
        """swift
        func fee(for price: Double) -> Double {
            <keyword> base = price <operator> <number>
            return log(base, <flag>)
        }
        """
      When the project is scanned with the options "--type2"
      Then no clones are reported

      Examples:
        | changed             | keyword | operator | number | flag  |
        | an operator         | let     | +        | 2      | true  |
        | let to var          | var     | *        | 2      | true  |
        | an integer to 2.5   | let     | *        | 2.5    | true  |
        | true to false       | let     | *        | 2      | false |

    Scenario: A copy with a statement added is neither
      Given the Swift file "A.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      And the Swift file "B.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            check(base)
            return log(base, price)
        }
        """
      When the project is scanned with the options "--type2"
      Then no clones are reported

  Rule: A renaming is one to one

    Each name in one copy stands for one name in the other, everywhere in the copy. Numbers and strings are held
    to it too, which the README doesn't say.

    Scenario: A struct of three Ints doesn't match one of a String, an Int and a String
      Given the Swift file "Summary.swift":
        """swift
        struct Summary {
            let issues: Int
            let errors: Int
            let warnings: Int
        }
        """
      And the Swift file "Finding.swift":
        """swift
        struct Finding {
            let file: String
            let line: Int
            let rule: String
        }
        """
      When the project is scanned with the options "--type2"
      Then no clones are reported

    Scenario: Other types that repeat in the same places do match
      Given the Swift file "Finding.swift":
        """swift
        struct Finding {
            let file: String
            let line: Int
            let rule: String
        }
        """
      And the Swift file "Reading.swift":
        """swift
        struct Reading {
            let low: Double
            let valid: Bool
            let high: Double
        }
        """
      When the project is scanned with the options "--type2"
      Then the clones reported are:
        | Finding.swift:1-5, Reading.swift:1-5 |

    Scenario Outline: A name, number or string used in other places breaks the match
      Given the Swift file "A.swift":
        """swift
        func gap(from start: Int, to end: Int) -> Int {
            let width = end - start
            return clamp(width, 1, 1, "cm", "cm")
        }
        """
      And the Swift file "B.swift":
        """swift
        func gap(from start: Int, to end: Int) -> Int {
            let width = <left> - <right>
            return clamp(width, <low>, <high>, "<unit>", "<label>")
        }
        """
      When the project is scanned with the options "--type2"
      Then no clones are reported

      Examples:
        | changed                         | left  | right | low | high | unit | label |
        | two names swapped               | start | end   | 1   | 1    | cm   | cm    |
        | one name used for two           | end   | end   | 1   | 1    | cm   | cm    |
        | two numbers where there was one | end   | start | 1   | 9    | cm   | cm    |
        | two strings where there was one | end   | start | 1   | 1    | cm   | mm    |

    Scenario: A loop that is consistent by itself is still a clone
      Given the Swift file "A.swift":
        """swift
        func total(of prices: [Int], plus fee: Int) -> Int {
            var sum = fee
            for price in prices {
                sum += price * 2
                record(price, sum)
            }
            return sum
        }
        """
      And the Swift file "B.swift":
        """swift
        func total(of prices: [Int], plus fee: Int) -> Int {
            var sum = fee
            for price in prices {
                sum += price * 2
                record(price, sum)
            }
            return fee
        }
        """
      When the project is scanned with the options "--type2"
      Then the clones reported are:
        | A.swift:3-6, B.swift:3-6 |
