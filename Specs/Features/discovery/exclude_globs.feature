Feature: --exclude drops the files whose path or name matches a glob
  Use it for your own files that aren't worth deduplicating, such as tests and fixtures. Build directories are skipped
  without being asked, unless one is the path to scan.

  Rule: A glob is tried against the whole path and against the bare file name

    The path is the one a report prints: the path given on the command line, then the file's path under it. With no
    path given it starts with ./, as the current directory is scanned as ".".

    Scenario Outline: A glob for the file name works in any directory
      Then the glob "<glob>" excludes "<path>": <excluded>

      Examples:
        | glob         | path                         | excluded |
        | *Tests.swift | CartTests.swift              | yes      |
        | *Tests.swift | Tests/Unit/CartTests.swift   | yes      |
        | *Tests.swift | Tests/Unit/CartFixture.swift | no       |
        | Cart.swift   | Sources/Shop/Cart.swift      | yes      |
        | Cart.swift   | Sources/Shop/BigCart.swift   | no       |

    Scenario Outline: * spans directories
      Then the glob "<glob>" excludes "<path>": <excluded>

      Examples:
        | glob            | path                             | excluded |
        | */Generated/*   | Sources/Generated/Cart.swift     | yes      |
        | */Generated/*   | Sources/App/Generated/UI/A.swift | yes      |
        | Sources/*.swift | Sources/App/UI/Cart.swift        | yes      |

    Scenario Outline: The glob has to match all of the path, or all of the name
      Then the glob "<glob>" excludes "<path>": <excluded>

      Examples:
        | glob               | path                         | excluded |
        | Generated          | Sources/Generated/Cart.swift | no       |
        | Generated/*        | Sources/Generated/Cart.swift | no       |
        | Generated/*        | ./Generated/Cart.swift       | no       |
        | ./Generated/*      | ./Generated/Cart.swift       | yes      |
        | */Generated/*      | ./Generated/Cart.swift       | yes      |
        | */Generated/*      | Generated/Cart.swift         | no       |
        | **/Generated/*     | Generated/Cart.swift         | no       |

    Scenario Outline: ? is one character, brackets are one of several, and case matters
      Then the glob "<glob>" excludes "<path>": <excluded>

      Examples:
        | glob             | path             | excluded |
        | Cart?.swift      | Cart2.swift      | yes      |
        | Cart?.swift      | Cart.swift       | no       |
        | Cart[12].swift   | Cart2.swift      | yes      |
        | Cart[12].swift   | Cart3.swift      | no       |
        | *tests.swift     | CartTests.swift  | no       |

  Rule: A run scans the files no --exclude glob matches

    Background:
      Given the Swift files:
        | Package.swift                 |
        | Sources/Cart.swift            |
        | Sources/Generated/Cart.swift  |
        | Sources/Cart.pb.swift         |
        | Tests/CartTests.swift         |

    Scenario: Without --exclude every Swift file is scanned
      When the project is scanned
      Then the files scanned are:
        | Package.swift                 |
        | Sources/Cart.pb.swift         |
        | Sources/Cart.swift            |
        | Sources/Generated/Cart.swift  |
        | Tests/CartTests.swift         |

    Scenario: --exclude can be given more than once, and a file that any glob matches is dropped
      When the project is scanned with the options "--exclude *Tests.swift --exclude */Generated/*"
      Then the files scanned are:
        | Package.swift                 |
        | Sources/Cart.pb.swift         |
        | Sources/Cart.swift            |

  Rule: Build directories are skipped wherever they are under the path scanned

    A build directory holds copies of other packages, which are duplication nobody here wrote.

    Background:
      Given the Swift files:
        | Sources/Cart.swift                      |
        | .build/checkouts/Lib/Lib.swift          |
        | .build-coverage/Lib.swift               |
        | .swiftpm/Lib.swift                      |
        | DerivedData/Lib.swift                   |
        | .git/Lib.swift                          |
        | Plugins/Lint/.build/checkouts/Lib.swift |
        | .buildkite/Hook.swift                   |

    # Any name that starts with .build counts, so .buildkite does, though it holds no build.
    Scenario: No option is needed
      When the project is scanned
      Then the files scanned are:
        | Sources/Cart.swift |

    Scenario: A directory named build, or whose name only starts with DerivedData, is scanned
      Given the Swift files:
        | build/Cart.swift         |
        | DerivedDataKit/Cart.swift |
      When the project is scanned
      Then the files scanned are:
        | DerivedDataKit/Cart.swift |
        | Sources/Cart.swift        |
        | build/Cart.swift          |

  Rule: A path given is scanned, though it is a build directory or is in one

    Naming it is asking for it. Only what is under the path is checked, so a build directory further down is skipped.

    Background:
      Given the Swift files:
        | Sources/Cart.swift                    |
        | .build/checkouts/Lib/Lib.swift        |
        | .build/checkouts/Lib/.build/Dep.swift |

    Scenario Outline: A folder is searched, but for the build directories in it
      When the path "<path>" is scanned
      Then the files scanned are:
        | .build/checkouts/Lib/Lib.swift |

      Examples:
        | path             |
        | .build           |
        | .build/checkouts |

    Scenario: A file is scanned
      When the path ".build/checkouts/Lib/.build/Dep.swift" is scanned
      Then the files scanned are:
        | .build/checkouts/Lib/.build/Dep.swift |
