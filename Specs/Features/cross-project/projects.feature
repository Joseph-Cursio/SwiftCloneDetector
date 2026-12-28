Feature: --cross-project reports the clones that span two projects or more
  For several apps that share a library. Each path is a project that uses the library, and each --shared path is the
  library. A clone inside one project is left out. One that spans projects is in one of two groups, by what there is to
  do about it: a hoist candidate belongs in the library, and one duplicated from shared is there already.

  Rule: A clone inside one project isn't reported

    Background:
      Given the Swift file "App1/Cart.swift":
        """swift
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices {
                sum += price
            }
            return sum
        }
        """
      And the Swift file "App1/Order.swift":
        """swift
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices {
                sum += price
            }
            return sum
        }
        """

    Scenario: Two copies in one project
      Given the Swift file "App2/Cart.swift":
        """swift
        struct Cart {}
        """
      When the project is scanned
      Then the clones reported are:
        | App1/Cart.swift:1-7, App1/Order.swift:1-7 |
      When the command "swift-clone-detector --cross-project App1 App2" is run
      Then no clones are reported

    Scenario: With a copy in another project too, every copy is listed
      Given the Swift file "App2/Cart.swift":
        """swift
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices {
                sum += price
            }
            return sum
        }
        """
      When the command "swift-clone-detector --cross-project App1 App2" is run
      Then the cross-project clones reported are:
        | group           | projects    | instances                                                      |
        | hoist candidate | App1 + App2 | App1/Cart.swift:1-7, App1/Order.swift:1-7, App2/Cart.swift:1-7 |

  Rule: A clone that is in a shared project is duplicated from shared, and any other is a hoist candidate

    Background:
      Given the Swift file "App1/Cart.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      And the Swift file "App2/Cart.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """

    Scenario: Copies in two consumers, and none in the library
      Given the Swift file "Library/Model.swift":
        """swift
        struct Model {}
        """
      When the command "swift-clone-detector --cross-project App1 App2 --shared Library" is run
      Then the cross-project clones reported are:
        | group           | projects    | instances                                |
        | hoist candidate | App1 + App2 | App1/Cart.swift:1-4, App2/Cart.swift:1-4 |

    Scenario: A copy in the library, however many consumers have it too
      Given the Swift file "Library/Fee.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      When the command "swift-clone-detector --cross-project App1 --shared Library" is run
      Then the cross-project clones reported are:
        | group                  | projects       | instances                                  |
        | duplicated from shared | App1 + Library | App1/Cart.swift:1-4, Library/Fee.swift:1-4 |
      When the command "swift-clone-detector --cross-project App1 App2 --shared Library" is run
      Then the cross-project clones reported are:
        | group                  | projects              | instances                                                       |
        | duplicated from shared | App1 + App2 + Library | App1/Cart.swift:1-4, App2/Cart.swift:1-4, Library/Fee.swift:1-4 |

    # The report says "a consumer re-copied" it, and to import it instead, but no consumer has it. Is it worth
    # reporting, and if so, in a group of its own?
    # https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/43
    @undecided
    Scenario: A clone that only shared projects have is reported as a consumer's copy
      When the command "swift-clone-detector --cross-project --shared App1 --shared App2" is run
      Then the cross-project clones reported are:
        | group                  | projects    | instances                                |
        | duplicated from shared | App1 + App2 | App1/Cart.swift:1-4, App2/Cart.swift:1-4 |

    # The option does nothing here: Library isn't scanned, and nothing says so. Should it be a usage error?
    # https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/44
    @undecided
    Scenario: --shared without --cross-project is ignored
      Given the Swift file "Library/Fee.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      When the command "swift-clone-detector App1 App2 --shared Library" is run
      Then the files scanned are:
        | App1/Cart.swift |
        | App2/Cart.swift |
      And the clones reported are:
        | App1/Cart.swift:1-4, App2/Cart.swift:1-4 |

  Rule: A file belongs to the project with the longest path that leads to it

    A symbolic link to a file counts only if no project holds the file itself.

    # The checkout is in the app's folder, but is a project of its own once it is named.
    Scenario: A library checked out under the app that uses it
      Given the Swift file "App/Cart.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      And the Swift file "App/.build/checkouts/Library/Fee.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      When the command "swift-clone-detector --cross-project App --shared App/.build/checkouts/Library" is run
      Then the cross-project clones reported are:
        | group                  | projects      | instances                                                      |
        | duplicated from shared | App + Library | App/.build/checkouts/Library/Fee.swift:1-4, App/Cart.swift:1-4 |

    Scenario: The longest path wins, whichever is given first
      Given the Swift file "App/Cart.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      And the Swift file "App/.build/checkouts/Library/Fee.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      When the command "swift-clone-detector --cross-project App/.build/checkouts/Library App" is run
      Then the cross-project clones reported are:
        | group           | projects      | instances                                                      |
        | hoist candidate | App + Library | App/.build/checkouts/Library/Fee.swift:1-4, App/Cart.swift:1-4 |

    Scenario: A folder whose name only starts like a project's is not in that project
      Given the Swift file "App/CoreData/Store.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      And the Swift file "App/Core/Model.swift":
        """swift
        struct Model {}
        """
      And the Swift file "App2/Store.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      When the command "swift-clone-detector --cross-project App App/Core App2" is run
      Then the cross-project clones reported are:
        | group           | projects   | instances                                          |
        | hoist candidate | App + App2 | App/CoreData/Store.swift:1-4, App2/Store.swift:1-4 |

    Scenario: A library in a folder of the app that is scanned with it
      Given the Swift file "App/Cart.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      And the Swift file "App/Library/Fee.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      When the command "swift-clone-detector --cross-project App --shared App/Library" is run
      Then the cross-project clones reported are:
        | group                  | projects      | instances                                     |
        | duplicated from shared | App + Library | App/Cart.swift:1-4, App/Library/Fee.swift:1-4 |

    Scenario Outline: The app is the current folder
      Given the Swift file "Cart.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      And the Swift file "Library/Fee.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      When the command "swift-clone-detector --cross-project <paths>" is run
      Then the cross-project clones reported are:
        | group                  | projects    | instances                                 |
        | duplicated from shared | . + Library | ./Cart.swift:1-4, <library>/Fee.swift:1-4 |

      Examples:
        | paths                | library   |
        | . --shared Library   | Library   |
        | . --shared ./Library | ./Library |

    # Fee.swift is under both paths, but it is one file, and the library's.
    Scenario: The library's own code is no copy of itself
      Given the Swift file "Cart.swift":
        """swift
        struct Cart {}
        """
      And the Swift file "Library/Fee.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      When the command "swift-clone-detector --cross-project . --shared Library" is run
      Then no clones are reported

  Rule: Projects are told apart by their paths, not by their names

    Scenario: Projects whose last folders have one name are named by more of their paths
      Given the Swift file "App1/Sources/Cart.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      And the Swift file "App2/Sources/Cart.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      When the command "swift-clone-detector --cross-project App1/Sources App2/Sources" is run
      Then the cross-project clones reported are:
        | group           | projects                    | instances                                                |
        | hoist candidate | App1/Sources + App2/Sources | App1/Sources/Cart.swift:1-4, App2/Sources/Cart.swift:1-4 |

    Scenario: A consumer's folder can have the library's name
      Given the Swift file "App/Core/Cart.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      And the Swift file "Library/Core/Fee.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      When the command "swift-clone-detector --cross-project App/Core --shared Library/Core" is run
      Then the cross-project clones reported are:
        | group                  | projects                | instances                                           |
        | duplicated from shared | App/Core + Library/Core | App/Core/Cart.swift:1-4, Library/Core/Fee.swift:1-4 |

  Rule: The options that say what a clone is work as they do without --cross-project

    Scenario: A renamed copy is a clone under --type2, and not under --type1
      Given the Swift file "App1/Cart.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      And the Swift file "App2/Order.swift":
        """swift
        func tax(on amount: Int) -> Int {
            let share = amount * 7
            return log(share, amount)
        }
        """
      When the command "swift-clone-detector --cross-project --type2 App1 App2" is run
      Then the cross-project clones reported are:
        | group           | projects    | instances                                 |
        | hoist candidate | App1 + App2 | App1/Cart.swift:1-4, App2/Order.swift:1-4 |
      When the command "swift-clone-detector --cross-project --type1 App1 App2" is run
      Then no clones are reported

    Scenario: A near copy is a clone under --type3
      Given the Swift file "App1/Cart.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      And the Swift file "App2/Cart.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            check(base)
            return log(base, price)
        }
        """
      When the command "swift-clone-detector --cross-project App1 App2" is run
      Then no clones are reported
      When the command "swift-clone-detector --cross-project --type3 App1 App2" is run
      Then the cross-project clones reported are:
        | group           | projects    | instances                                |
        | hoist candidate | App1 + App2 | App1/Cart.swift:1-4, App2/Cart.swift:1-5 |
