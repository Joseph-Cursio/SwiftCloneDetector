Feature: The paths on the command line are the files to scan, and the folders to search for them
  A folder is searched at any depth for .swift files, though a link in it to another folder isn't followed. All the
  files found, whichever path led to them, are compared with each other in one scan. Build directories, generated files
  and those --exclude names are left out, as the features beside this one show.

  Rule: A folder leads to every .swift file in it, at any depth

    Background:
      Given the Swift files:
        | Package.swift                  |
        | Sources/Cart.swift             |
        | Sources/Shop/UI/CartView.swift |
        | Tests/CartTests.swift          |

    Scenario: Only what is under the folder is scanned
      When the path "Sources" is scanned
      Then the files scanned are:
        | Sources/Cart.swift             |
        | Sources/Shop/UI/CartView.swift |

    Scenario: With no path, the current folder is searched
      When the command "swift-clone-detector" is run
      Then the files scanned are:
        | ./Package.swift                  |
        | ./Sources/Cart.swift             |
        | ./Sources/Shop/UI/CartView.swift |
        | ./Tests/CartTests.swift          |

    # The hidden folders that are skipped are the build directories, such as .build and .swiftpm, and .git.
    Scenario: Hidden files and folders are searched too
      Given the Swift files:
        | Sources/.Draft.swift           |
        | Sources/.scripts/Release.swift |
      When the path "Sources" is scanned
      Then the files scanned are:
        | Sources/.Draft.swift           |
        | Sources/.scripts/Release.swift |
        | Sources/Cart.swift             |
        | Sources/Shop/UI/CartView.swift |

  Rule: A file is named by the path given, then its path under it

    Scenario Outline: The same file, by other paths
      Given the Swift files:
        | Sources/Cart.swift |
      When the command "swift-clone-detector <path>" is run
      Then the files scanned are:
        | <file> |

      Examples:
        | path               | file                 |
        | Sources            | Sources/Cart.swift   |
        | Sources/           | Sources/Cart.swift   |
        | ./Sources          | ./Sources/Cart.swift |
        | .                  | ./Sources/Cart.swift |
        | Sources/Cart.swift | Sources/Cart.swift   |

  Rule: Only a file whose name ends in .swift is scanned

    Background:
      Given the Swift files:
        | Sources/Cart.swift          |
        | Sources/Cart.swift.orig     |
        | Sources/Cart.swiftinterface |
        | Sources/Order.SWIFT         |

    Scenario: Other files in a folder are left out, whatever they hold
      When the path "Sources" is scanned
      Then the files scanned are:
        | Sources/Cart.swift |

    Scenario: So is one given by its own path
      When the command "swift-clone-detector Sources/Cart.swift Sources/Cart.swift.orig" is run
      Then the files scanned are:
        | Sources/Cart.swift |

  Rule: Several paths are one scan

    Background:
      Given the Swift file "Sources/Cart.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      And the Swift file "Tests/CartTests.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """

    Scenario: A clone can have a copy under each path
      When the path "Sources" is scanned
      Then no clones are reported
      When the path "Tests" is scanned
      Then no clones are reported
      When the command "swift-clone-detector Sources Tests" is run
      Then the clones reported are:
        | Sources/Cart.swift:1-4, Tests/CartTests.swift:1-4 |

    Scenario Outline: A file that two paths lead to is scanned once
      When the command "swift-clone-detector <paths>" is run
      Then no clones are reported
      And the files scanned are:
        | Sources/Cart.swift |

      Examples:
        | paths                                 |
        | Sources Sources                       |
        | Sources Sources/Cart.swift            |
        | Sources/Cart.swift Sources/Cart.swift |

    Scenario Outline: A file is the same one however its path is written, and is named by the first
      When the command "swift-clone-detector <paths>" is run
      Then no clones are reported
      And the files scanned are:
        | <file> |

      Examples:
        | paths                                   | file                 |
        | Sources ./Sources                       | Sources/Cart.swift   |
        | ./Sources Sources                       | ./Sources/Cart.swift |
        | Sources/Cart.swift ./Sources/Cart.swift | Sources/Cart.swift   |

    # This is also how --cross-project gives the file to a project. See cross-project/projects.feature.
    Scenario Outline: Of a folder and one inside it, the inner one names the file, whichever is given first
      When the command "swift-clone-detector <paths>" is run
      Then the files scanned are:
        | ./Tests/CartTests.swift |
        | Sources/Cart.swift      |

      Examples:
        | paths     |
        | . Sources |
        | Sources . |

  Rule: The order the files are found in makes no difference

    They are compared in the order of their names, as the file system may list a folder in any order.

    # The copy in Keep.swift shares enough names with each of the others, but they share too few with each other. So it
    # makes a clone with one of them, and that is the first by name.
    Scenario Outline: The same files, in another order
      Given the Swift file "Buy.swift":
        """swift
        func buy() {
            cart.add(price + 1)
            show(price, label)
        }
        """
      And the Swift file "Keep.swift":
        """swift
        func keep() {
            cart.add(price + 1)
            store(price, key)
        }
        """
      And the Swift file "Send.swift":
        """swift
        func send() {
            queue.add(item + 1)
            store(item, key)
        }
        """
      When the command "swift-clone-detector --sequence --min-mass 15 <files>" is run
      Then the clones reported are:
        | Buy.swift:2-3, Keep.swift:2-3 |

      Examples:
        | files                           |
        | Buy.swift Keep.swift Send.swift |
        | Keep.swift Send.swift Buy.swift |
        | Send.swift Buy.swift Keep.swift |
        | Send.swift Keep.swift Buy.swift |

  Rule: What can't be read is left out, and the report doesn't say so

    It is a usage error only when no file is left to scan.

    # A folder renamed, or a typo in a CI job, takes files out of the scan, and the job still passes. Should a path that
    # isn't there be a usage error?
    # https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/45
    @undecided
    Scenario: A path that doesn't exist is ignored if another has files
      Given the Swift file "Sources/Cart.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      And the Swift file "Tests/CartTests.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      When the command "swift-clone-detector Sources Tests" is run
      Then the clones reported are:
        | Sources/Cart.swift:1-4, Tests/CartTests.swift:1-4 |
      When the command "swift-clone-detector Test Sources" is run
      Then no clones are reported
      And the files scanned are:
        | Sources/Cart.swift |

    # The report counts the files it read, and doesn't say that there was another. Should it name the file, as it says
    # how many generated files were skipped?
    # https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/46
    @undecided
    Scenario: A file that isn't UTF-8 is not scanned
      Given the Swift file "Cart.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      And the Swift file "Menu.swift", saved as Latin-1:
        """swift
        // What the café charges.
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      When the project is scanned
      Then no clones are reported
      And the files scanned are:
        | Cart.swift |
      # The same text, now in UTF-8.
      When "Menu.swift" is changed to:
        """swift
        // What the café charges.
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      And the project is scanned
      Then the clones reported are:
        | Cart.swift:1-4, Menu.swift:2-5 |
