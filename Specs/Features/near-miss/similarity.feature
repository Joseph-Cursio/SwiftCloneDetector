Feature: --type3 reports copies that are nearly the same, by a score from 0 to 1
  For copies that have drifted: a statement was added, removed or changed since. The score says how much of its
  structure two pieces of code share, and --similarity, 0.85 by default, is the least that is reported.

  A copy that differs only in its names, numbers and strings, renamed one to one, isn't a near copy, but a renamed one,
  which is for the default pass. See exact/renaming.feature. Near copies also have to share some of their names, as all
  of these do.

  Rule: A copy with a statement added, removed or changed is a near copy

    Scenario Outline: One statement differs
      Given the Swift file "A.swift":
        """swift
        func total(of prices: [Int], plus fee: Int) -> Int {
            var sum = fee
            for price in prices {
                sum += price * 2
                record(price, sum)
            }
            // Done.
            return sum
        }
        """
      And the Swift file "B.swift":
        """swift
        func total(of prices: [Int], plus fee: Int) -> Int {
            var sum = fee
            for price in prices {
                sum += price * 2
                <in the loop>
            }
            <after it>
            return sum
        }
        """
      When the project is scanned with the options "--type3"
      Then the clones reported are:
        | A.swift:1-9, B.swift:1-9 |

      Examples:
        | statement | in the loop         | after it    |
        | added     | record(price, sum)  | report(sum) |
        | removed   | // Not recorded.    | // Done.    |
        | changed   | history.append(sum) | // Done.    |

  Rule: --similarity is the least score that is reported

    Background:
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

    Scenario: A copy that has drifted further needs a lower threshold
      Given the Swift file "B.swift":
        """swift
        func total(of prices: [Int], plus fee: Int) -> Int {
            guard fee > 0 else { return 0 }
            var sum = fee
            for price in prices {
                sum += price * 2
                record(price, sum)
            }
            if sum > 100 { report(sum) }
            return sum
        }
        """
      When the project is scanned with the options "--type3"
      Then no clones are reported
      When the project is scanned with the options "--type3 --similarity 0.65"
      Then the clones reported are:
        | A.swift:1-8, B.swift:1-10 |

    # The score counts the kinds of syntax in the code. It doesn't see their order, or tell + from - or let from var,
    # so the report calls these copies 100% similar, though they aren't exact.
    Scenario Outline: A copy with only its order, an operator, or let and var changed has the highest score
      Given the Swift file "B.swift":
        """swift
        func total(of prices: [Int], plus fee: Int) -> Int {
            <keyword> sum = fee
            for price in prices {
                <first>
                <second>
            }
            return sum
        }
        """
      When the project is scanned with the options "--type3 --similarity 1"
      Then the clones reported are:
        | A.swift:1-8, B.swift:1-8 |

      Examples:
        | changed              | keyword | first              | second             |
        | two statements moved | var     | record(price, sum) | sum += price * 2   |
        | an operator          | var     | sum -= price * 2   | record(price, sum) |
        | var to let           | let     | sum += price * 2   | record(price, sum) |

  Rule: Syntax that less of the code has counts for more

    # The guard is what differs, and none of the functions in Help.swift has one. So with them the score is lower. The
    # overlap asked for keeps those functions out of the clone.
    Scenario: A guard that the rest of the code does without
      Given the Swift file "Cart.swift":
        """swift
        func showCart() {
            title("Cart", size)
            list(items, style)
            footer(total, tax)
            button("Pay", action)
        }
        """
      And the Swift file "Checkout.swift":
        """swift
        func showCart() {
            title("Cart", size)
            guard let user = session?.user, !items.isEmpty else {
                return
            }
            list(items, style)
            footer(total, tax)
            button("Pay", action)
        }
        """
      When the project is scanned with the options "--type3 --similarity 0.8"
      Then the clones reported are:
        | Cart.swift:1-6, Checkout.swift:1-9 |
      Given the Swift file "Help.swift":
        """swift
        func showHelp() {
            title("Help", size)
            list(topics, style)
            footer(version, year)
        }
        func showAbout() {
            image("logo", width)
            text(version, year)
            link("Site", address)
        }
        func showLogin() {
            title("Login", size)
            field("Name", name)
            field("Password", password)
        }
        func showTerms() {
            title("Terms", size)
            text(terms, year)
            button("Agree", accept)
        }
        """
      When the project is scanned with the options "--type3 --similarity 0.8 --min-identifier-overlap 0.6"
      Then no clones are reported
      When the project is scanned with the options "--type3 --similarity 0.8 --min-identifier-overlap 0.6 --uniform-weighting"
      Then the clones reported are:
        | Cart.swift:1-6, Checkout.swift:1-9 |

  Rule: Every two copies in a clone reach the threshold

    B is A with one statement more, and C is B with another. A and B are near copies at 0.82, and so are B and C,
    but A and C are too far apart.

    Background:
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
            if sum > 100 {
                report(sum)
            }
            return sum
        }
        """
      And the Swift file "C.swift":
        """swift
        func total(of prices: [Int], plus fee: Int) -> Int {
            var sum = fee
            for price in prices {
                sum += price * 2
                record(price, sum)
            }
            if sum > 100 {
                report(sum)
            }
            guard sum < 900 else {
                report(sum)
                return fee
            }
            return sum
        }
        """

    Scenario: Copies that are near only to the one between them aren't one clone
      When the command "swift-clone-detector --type3 --similarity 0.82 A.swift C.swift" is run
      Then no clones are reported
      When the project is scanned with the options "--type3 --similarity 0.82"
      Then the clones reported are:
        | B.swift:1-11, C.swift:1-15 |
      When the project is scanned with the options "--type3 --similarity 0.7"
      Then the clones reported are:
        | A.swift:1-8, B.swift:1-11, C.swift:1-15 |

    # Each copy goes in one clone, and the largest is placed first. So B goes with C, and nothing says that A is a near
    # copy of B. The README gives this as a limit. Should A and B be reported as a clone of their own?
    # https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/50
    @undecided
    Scenario: A near copy goes unreported when the other one is near to something larger too
      When the command "swift-clone-detector --type3 --similarity 0.82 A.swift B.swift" is run
      Then the clones reported are:
        | A.swift:1-8, B.swift:1-11 |
      When the command "swift-clone-detector --type3 --similarity 0.82 A.swift B.swift C.swift" is run
      Then the clones reported are:
        | B.swift:1-11, C.swift:1-15 |

  Rule: Only the same kind of construct is compared

    Background:
      Given the Swift file "Cart.swift":
        """swift
        struct Cart {
            let name: String
            var isOpen: Bool { name != "" }
            enum Status { case open, closed }

            init(prices: [Int]) {
                var sum = 0
                for price in prices {
                    sum += price * 2
                    record(price, sum)
                }
                finish(sum)
                isLoaded = true
            }
        }
        """

    Scenario: A function outside a type isn't compared with an initializer
      Given the Swift file "Load.swift":
        """swift
        func load(prices: [Int]) {
            var sum = 0
            for price in prices {
                sum += price * 2
                record(price, sum)
            }
            finish(sum)
        }
        """
      When the project is scanned with the options "--type3 --similarity 0.7"
      Then no clones are reported
      When "Cart.swift" is changed to:
        """swift
        struct Cart {
            let name: String
            var isOpen: Bool { name != "" }
            enum Status { case open, closed }

            func load(prices: [Int]) {
                var sum = 0
                for price in prices {
                    sum += price * 2
                    record(price, sum)
                }
                finish(sum)
                isLoaded = true
            }
        }
        """
      And the project is scanned with the options "--type3 --similarity 0.7"
      Then the clones reported are:
        | Cart.swift:6-14, Load.swift:1-8 |

    # Any two members are of one kind. So are any two statements, and a top-level declaration counts as a statement. So
    # a function and an initializer are told apart only when one is a member and the other isn't. Should a method
    # be compared with an initializer?
    # https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/51
    @undecided
    Scenario: A method is compared with an initializer, as both are members
      Given the Swift file "Order.swift":
        """swift
        extension Order {
            func load(prices: [Int]) {
                var sum = 0
                for price in prices {
                    sum += price * 2
                    record(price, sum)
                }
                finish(sum)
            }
        }
        """
      When the project is scanned with the options "--type3 --similarity 0.7"
      Then the clones reported are:
        | Cart.swift:6-14, Order.swift:2-9 |

    # The same question, for a function and a struct. There is little in the struct but the initializer, so they score
    # high.
    # https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/51
    @undecided
    Scenario: A function is compared with a struct, as both are at the top level
      Given the Swift file "Load.swift":
        """swift
        func load(prices: [Int]) {
            var sum = 0
            for price in prices {
                sum += price * 2
                record(price, sum)
            }
            finish(sum)
        }
        """
      When "Cart.swift" is changed to:
        """swift
        struct Cart {
            init(prices: [Int]) {
                var sum = 0
                for price in prices {
                    sum += price * 2
                    record(price, sum)
                }
                finish(sum)
                isLoaded = true
            }
        }
        """
      And the project is scanned with the options "--type3 --similarity 0.7"
      Then the clones reported are:
        | Cart.swift:1-11, Load.swift:1-8 |

  Rule: Code isn't a near copy of the code around it

    # The loop is nearly all there is to the function, so the two score high. They are still one piece of code.
    Scenario: A function and the loop inside it
      Given the Swift file "Pump.swift":
        """swift
        func drain() {
            while !buffer.isEmpty {
                let line = buffer.removeFirst()
                count += line.count
                if line.hasPrefix("#") {
                    skipped.append(line)
                }
                print(line, count)
            }
        }
        """
      When the project is scanned with the options "--type3 --similarity 0.7"
      Then no clones are reported
      Given the Swift file "main.swift":
        """swift
        while !buffer.isEmpty {
            let line = buffer.removeFirst()
            count += line.count
            if line.hasPrefix("#") {
                skipped.append(line)
            }
            print(line, count)
        }
        """
      When the project is scanned with the options "--type3 --similarity 0.7"
      Then the clones reported are:
        | Pump.swift:1-10, main.swift:1-8 |

    # Each do statement also scores over 0.85 with the function around it, and the two functions are too far apart.
    Scenario: Two near copies are reported when each is also near to the function around it
      Given the Swift file "Export.swift":
        """swift
        func export(to url: URL) {
            queue.wait(for: 5)
            do {
                let data = try encode(items)
                try data.write(to: url)
                log("saved", items.count)
                names = [url.path, "copy"]
            } catch {
                log("failed", items.count)
                show(error)
            }
        }
        """
      And the Swift file "Save.swift":
        """swift
        func save() {
            do {
                let data = try encode(items)
                try data.write(to: url)
                log("saved", items.count)
            } catch {
                log("failed", items.count)
                show(error)
            }
        }
        """
      When the project is scanned with the options "--type3"
      Then the clones reported are:
        | Export.swift:3-11, Save.swift:2-9 |
      When the project is scanned with the options "--type3 --similarity 0.8"
      Then the clones reported are:
        | Export.swift:1-12, Save.swift:1-10 |
      When "Save.swift" is changed to:
        """swift
        do {
            let data = try encode(items)
            try data.write(to: url)
            log("saved", items.count)
        } catch {
            log("failed", items.count)
            show(error)
        }
        """
      And the project is scanned with the options "--type3 --similarity 0.75"
      Then the clones reported are:
        | Export.swift:3-11, Save.swift:1-8 |

    # The do statement in Export.swift is also near to the whole function in Save.swift. The copy is the do statement in
    # that function, being the same kind of statement.
    Scenario: A copy is found inside the function around it, not taken to be that function
      Given the Swift file "Export.swift":
        """swift
        do {
            let data = try encode(items)
            try data.write(to: url)
            log("saved", items.count)
            show(url.path)
            size += data.count
            names = [url.path, "copy"]
        } catch {
            log("failed", items.count)
            show(error)
        }
        """
      And the Swift file "Save.swift":
        """swift
        do {
            let data = try encode(items)
            try data.write(to: url)
            log("saved", items.count)
            show(url.path)
        } catch {
            log("failed", items.count)
            show(error)
        }
        """
      When the project is scanned with the options "--type3 --similarity 0.75"
      Then the clones reported are:
        | Export.swift:1-11, Save.swift:1-9 |
      When "Export.swift" is changed to:
        """swift
        func export(to url: URL) {
            while queue.isBusy {
                queue.wait(for: 5)
            }
            guard let last = items.last, last.isNew else {
                return
            }
            do {
                let data = try encode(items)
                try data.write(to: url)
                log("saved", items.count)
                show(url.path)
                size += data.count
                names = [url.path, "copy"]
            } catch {
                log("failed", items.count)
                show(error)
            }
        }
        """
      And "Save.swift" is changed to:
        """swift
        func save() {
            do {
                let data = try encode(items)
                try data.write(to: url)
                log("saved", items.count)
                show(url.path)
            } catch {
                log("failed", items.count)
                show(error)
            }
        }
        """
      And the project is scanned with the options "--type3 --similarity 0.75"
      Then the clones reported are:
        | Export.swift:8-18, Save.swift:2-10 |

    # The if statement scores over 0.85 with the other two calls, but it isn't one of them: the call inside it is.
    Scenario: Copies of a statement are one clone, though one of them has an if statement around it
      Given the Swift file "Write.swift":
        """swift
        func first(_ root: URL, _ manifest: String) {
            makeFolder(root)
            try? manifest.write(
                toFile: (root as NSString).appendingPathComponent("Package.swift"),
                atomically: true, encoding: .utf8, mode: [.owner, .group], log: { log(root, $0.name) }
            )
        }
        func second(_ root: URL, _ manifest: String, withManifest: Bool) {
            if withManifest {
                try? manifest.write(
                    toFile: (root as NSString).appendingPathComponent("Package.swift"),
                    atomically: true, encoding: .utf8, mode: [.owner, .group], log: { log(root, $0.name) }
                )
            }
            for name in names { print(name); add(name) }
            while isBusy { wait() }
        }
        func third(_ root: URL, _ manifest: String) {
            switch root { case .a: open(root); default: close(root) }
            try? manifest.lowercased().write(
                toFile: (root as NSString).appendingPathComponent("Package.swift"),
                atomically: true, encoding: .utf8, mode: [.owner, .group], log: { log(root, $0.name) }
            )
        }
        """
      When the project is scanned with the options "--type3"
      Then the clones reported are:
        | Write.swift:3-6, Write.swift:10-13, Write.swift:20-23 |

  Rule: A clone with only some of the copies of another isn't reported

    # Outside a type, each function is also a statement of its file. As statements, the two in Cart.swift and
    # Order.swift score 98%, but they are only two of the three copies.
    Scenario: A function with near copies both inside and outside a type is one clone
      Given the Swift file "Cart.swift":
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
      And the Swift file "Order.swift":
        """swift
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices {
                sum += price
            }
            print(sum, prices)
            return sum
        }
        """
      And the Swift file "Report.swift":
        """swift
        struct Report {
            let title: String
            let names: [String: Int]
            var isEmpty = true

            func total(of prices: [Int]) -> Int {
                var sum = 0
                for price in prices {
                    sum += price
                }
                return sum
            }
        }
        """
      When the project is scanned with the options "--type3"
      Then the clones reported are:
        | Cart.swift:1-8, Order.swift:1-8, Report.swift:6-12 |

    Scenario: All the near copies are listed though those inside types are in a larger clone
      Given the Swift file "Cart.swift":
        """swift
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices {
                sum += price
            }
            send(sum + 1)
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
            post(sum, prices, 2)
            return sum
        }
        """
      And the Swift file "Refund.swift":
        """swift
        struct Refund {
            let title: String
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
            let title: String
            let names: [String: Int]
            var isEmpty = true

            func total(of prices: [Int]) -> Int {
                var sum = 0
                for price in prices {
                    sum += price
                }
                print(sum, prices)
                return sum
            }
        }
        """
      When the project is scanned with the options "--type3"
      Then the clones reported are:
        | Refund.swift:1-14, Report.swift:1-14                                  |
        | Cart.swift:1-8, Order.swift:1-8, Refund.swift:6-13, Report.swift:6-13 |

  Rule: Exact and renamed copies aren't near copies

    Scenario Outline: A copy that the default pass reports
      Given the Swift file "A.swift":
        """swift
        func gap(from start: Int, to end: Int) -> Int {
            let width = end - start
            record(width)
            return clamp(width, 1, 9)
        }
        """
      And the Swift file "B.swift":
        """swift
        func gap(from start: Int, to end: Int) -> Int {
            let <local> = end - start
            record(<local>)
            return clamp(<local>, 1, <most>)
        }
        """
      When the project is scanned with the options "--type3"
      Then no clones are reported
      When the project is scanned
      Then the clones reported are:
        | A.swift:1-5, B.swift:1-5 |

      Examples:
        | copy    | local | most |
        | exact   | width | 9    |
        | renamed | size  | 5    |

    Scenario: Two exact copies are both listed beside a near copy of them
      Given the Swift file "A.swift":
        """swift
        func gap(from start: Int, to end: Int) -> Int {
            let width = end - start
            record(width)
            return clamp(width, 1, 9)
        }
        """
      And the Swift file "B.swift":
        """swift
        func gap(from start: Int, to end: Int) -> Int {
            let width = end - start
            record(width)
            return clamp(width, 1, 9)
        }
        """
      And the Swift file "C.swift":
        """swift
        func gap(from start: Int, to end: Int) -> Int {
            let width = end - start
            record(width)
            report(width)
            return clamp(width, 1, 9)
        }
        """
      When the project is scanned with the options "--type3"
      Then the clones reported are:
        | A.swift:1-5, B.swift:1-5, C.swift:1-6 |

    # B is a near copy of A and D, which are the same, but goes with C, as in the rule above. A and D are left as a
    # clone of their own, 100% similar, though the two alone aren't reported. Should they be left to the default pass?
    # https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/50
    @undecided
    Scenario: Two exact copies are a clone by themselves when the near copy of both goes elsewhere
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
            if sum > 100 {
                report(sum)
            }
            return sum
        }
        """
      And the Swift file "C.swift":
        """swift
        func total(of prices: [Int], plus fee: Int) -> Int {
            var sum = fee
            for price in prices {
                sum += price * 2
                record(price, sum)
            }
            if sum > 100 {
                report(sum)
            }
            guard sum < 900 else {
                report(sum)
                return fee
            }
            return sum
        }
        """
      And the Swift file "D.swift":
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
      When the command "swift-clone-detector --type3 --similarity 0.82 A.swift D.swift" is run
      Then no clones are reported
      When the project is scanned with the options "--type3 --similarity 0.82"
      Then the clones reported are:
        | B.swift:1-11, C.swift:1-15 |
        | A.swift:1-8, D.swift:1-8   |

    # Exact copies are left to the default pass, but that pass doesn't report this one: with start and end
    # swapped, it isn't renamed one to one. --type3 doesn't look at which name is where, so it takes the copy for an
    # exact one and leaves it out. One more statement makes it a near copy, so of the two, the closer copy is the one
    # that is missed. Should --type3 report it?
    # https://github.com/Joseph-Cursio/SwiftCloneDetector/issues/52
    @undecided
    Scenario: A copy with two names swapped is neither a renamed copy nor a near one
      Given the Swift file "A.swift":
        """swift
        func gap(from start: Int, to end: Int) -> Int {
            let width = end - start
            record(width, start)
            return clamp(width, 1, end)
        }
        """
      And the Swift file "B.swift":
        """swift
        func gap(from start: Int, to end: Int) -> Int {
            let width = start - end
            record(width, start)
            return clamp(width, 1, end)
        }
        """
      When the project is scanned with the options "--type2 --type3"
      Then no clones are reported
      When "B.swift" is changed to:
        """swift
        func gap(from start: Int, to end: Int) -> Int {
            let width = start - end
            record(width, start)
            report(width)
            return clamp(width, 1, end)
        }
        """
      And the project is scanned with the options "--type3"
      Then the clones reported are:
        | A.swift:1-5, B.swift:1-6 |
