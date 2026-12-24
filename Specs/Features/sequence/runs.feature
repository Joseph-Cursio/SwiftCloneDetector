Feature: --sequence finds a run of statements or members copied from one body to another
  The default pass compares one declaration, statement, closure or switch case at a time, so it misses a few lines
  lifted out of one function into the middle of another. --sequence looks for those: two or more statements in a row, or
  two or more members of a type, that are in another place too. It lets names differ as the default pass does, if one
  renaming holds for the whole run.

  A clone is listed from the first line of the run to the last. It is the run as a whole that has to be 20 syntax nodes
  over 2 lines. The runs of a clone must also share some of their names, which is for near-miss/shared_names.feature:
  here they always share enough.

  Rule: A run is two or more statements or members in a row

    Scenario: Statements in the middle of two functions that are otherwise different
      Given the Swift file "Checkout.swift":
        """swift
        func checkout(_ cart: Cart) {
            guard cart.isOpen else { return }
            let price = cart.subtotal * 2
            let label = format(price)
            show(label, price)
            cart.close()
        }
        """
      And the Swift file "Refund.swift":
        """swift
        func refund(_ cart: Cart) -> Bool {
            cart.refunds += 1
            let price = cart.subtotal * 2
            let label = format(price)
            show(label, price)
            return true
        }
        """
      When the project is scanned
      Then no clones are reported
      When the project is scanned with the options "--sequence"
      Then the clones reported are:
        | Checkout.swift:3-5, Refund.swift:3-5 |

    Scenario: The whole body of a function, copied into a closure
      Given the Swift file "Save.swift":
        """swift
        func save(_ note: Note) {
            note.trim()
            let text = encode(note)
            store.write(text, to: note.path)
        }
        """
      And the Swift file "SaveButton.swift":
        """swift
        let button = Button("Save") {
            note.trim()
            let text = encode(note)
            store.write(text, to: note.path)
        }
        """
      When the project is scanned
      Then no clones are reported
      When the project is scanned with the options "--sequence"
      Then the clones reported are:
        | Save.swift:2-4, SaveButton.swift:2-4 |

    Scenario: Properties and a method of two types
      Given the Swift file "Cart.swift":
        """swift
        final class Cart {
            init() {}
            var items: [Item] = []
            var isEmpty = true
            func clear() { items = [] }
        }
        """
      And the Swift file "Wishlist.swift":
        """swift
        struct Wishlist {
            let owner: String
            var items: [Item] = []
            var isEmpty = true
            func clear() { items = [] }
            enum Kind {}
        }
        """
      When the project is scanned
      Then no clones are reported
      When the project is scanned with the options "--sequence"
      Then the clones reported are:
        | Cart.swift:3-5, Wishlist.swift:3-5 |

    # The loop is a clone by itself, so the default pass is the one that finds it.
    Scenario: One statement is not a run, however large
      Given the Swift file "Total.swift":
        """swift
        func total(of prices: [Int]) -> Int {
            var sum = 0
            for price in prices where price > 0 {
                sum += price * 2 + 1
            }
            return sum
        }
        """
      And the Swift file "Add.swift":
        """swift
        func add(_ prices: [Int], to sum: inout Int) {
            check(prices)
            for price in prices where price > 0 {
                sum += price * 2 + 1
            }
            print("added")
        }
        """
      When the project is scanned
      Then the clones reported are:
        | Add.swift:3-5, Total.swift:3-5 |
      When the project is scanned with the options "--sequence"
      Then no clones are reported

  Rule: It is the run as a whole that has to reach the three minimums

    # The names are price, cart, subtotal, label, format and show.
    Scenario Outline: A run of 59 nodes, 3 lines and 6 names
      Given the Swift file "Checkout.swift":
        """swift
        func checkout(_ cart: Cart) {
            guard cart.isOpen else { return }
            let price = cart.subtotal * 2
            let label = format(price)
            show(label, price)
            cart.close()
        }
        """
      And the Swift file "Refund.swift":
        """swift
        func refund(_ cart: Cart) -> Bool {
            cart.refunds += 1
            let price = cart.subtotal * 2
            let label = format(price)
            show(label, price)
            return true
        }
        """
      When the project is scanned with the options "--sequence --min-mass 59 --min-lines 3 --min-distinct-identifiers 6"
      Then the clones reported are:
        | Checkout.swift:3-5, Refund.swift:3-5 |
      When the project is scanned with the options "--sequence <options>"
      Then no clones are reported

      Examples:
        | one too few | options                                                  |
        | nodes       | --min-mass 60 --min-lines 3 --min-distinct-identifiers 6 |
        | lines       | --min-mass 59 --min-lines 4 --min-distinct-identifiers 6 |
        | names       | --min-mass 59 --min-lines 3 --min-distinct-identifiers 7 |

  Rule: The longest run is the one reported

    Scenario: A place with only part of the run makes a second clone, of that part
      Given the Swift file "Checkout.swift":
        """swift
        func checkout(_ cart: Cart) {
            guard cart.isOpen else { return }
            let price = cart.subtotal * 2
            let label = format(price)
            show(label, price)
            cart.close()
        }
        """
      And the Swift file "Refund.swift":
        """swift
        func refund(_ cart: Cart) -> Bool {
            cart.refunds += 1
            let price = cart.subtotal * 2
            let label = format(price)
            show(label, price)
            return true
        }
        """
      And the Swift file "Preview.swift":
        """swift
        func preview(_ cart: Cart) -> String {
            let price = cart.subtotal * 2
            let label = format(price)
            return label
        }
        """
      When the project is scanned with the options "--sequence"
      Then the clones reported are:
        | Checkout.swift:3-5, Refund.swift:3-5                    |
        | Checkout.swift:3-4, Preview.swift:2-3, Refund.swift:3-4 |

    Scenario: A run inside a statement of a longer run isn't reported again
      Given the Swift file "Checkout.swift":
        """swift
        func checkout(_ cart: Cart) {
            cart.lock()
            for item in cart.items {
                let price = item.price * 2
                show(item, price)
            }
            show(cart, total)
        }
        """
      And the Swift file "Refund.swift":
        """swift
        func refund(_ cart: Cart) -> Bool {
            cart.refunds += 1
            for item in cart.items {
                let price = item.price * 2
                show(item, price)
            }
            show(cart, total)
            return true
        }
        """
      When the project is scanned with the options "--sequence"
      Then the clones reported are:
        | Checkout.swift:3-7, Refund.swift:3-7 |

  Rule: The copies in a clone never overlap

    # Lines 2-3 are the same as lines 3-4, but that is one run moved down a line, not two copies of it.
    Scenario: One statement repeated is a clone once there are two runs side by side
      Given the Swift file "Cache.swift":
        """swift
        func warmUp(_ cache: Cache) {
            cache.load(page, size, from: disk)
            cache.load(page, size, from: disk)
            cache.load(page, size, from: disk)
        }
        """
      When the project is scanned with the options "--sequence"
      Then no clones are reported
      When "Cache.swift" is changed to:
        """swift
        func warmUp(_ cache: Cache) {
            cache.load(page, size, from: disk)
            cache.load(page, size, from: disk)
            cache.load(page, size, from: disk)
            cache.load(page, size, from: disk)
        }
        """
      And the project is scanned with the options "--sequence"
      Then the clones reported are:
        | Cache.swift:2-3, Cache.swift:4-5 |

    # The fifth statement hides the clone. It makes the longest run three statements, lines 2-4 and 4-6, which overlap,
    # and the shorter run isn't tried instead. Lines 2-3 are still copied at 4-5, so should they still be reported?
    @undecided
    Scenario: Two runs side by side are lost when the pattern goes on for half a turn
      Given the Swift file "Corner.swift":
        """swift
        func drawCorner(with pen: Pen) {
            pen.move(by: side, width)
            turn(pen, angle)
            pen.move(by: side, width)
            turn(pen, angle)
        }
        """
      When the project is scanned with the options "--sequence"
      Then the clones reported are:
        | Corner.swift:2-3, Corner.swift:4-5 |
      When "Corner.swift" is changed to:
        """swift
        func drawCorner(with pen: Pen) {
            pen.move(by: side, width)
            turn(pen, angle)
            pen.move(by: side, width)
            turn(pen, angle)
            pen.move(by: side, width)
        }
        """
      And the project is scanned with the options "--sequence"
      Then no clones are reported

  Rule: One renaming holds for the whole run

    Background:
      Given the Swift file "Checkout.swift":
        """swift
        func checkout(_ cart: Cart) {
            guard cart.isOpen else { return }
            let price = cart.subtotal(in: currency) * 2
            show(price, currency, on: screen)
        }
        """

    Scenario: A name changed in every statement of the run
      Given the Swift file "Refund.swift":
        """swift
        func refund(_ cart: Cart) -> Bool {
            cart.refunds += 1
            let amount = cart.subtotal(in: currency) * 2
            show(amount, currency, on: screen)
            return true
        }
        """
      When the project is scanned with the options "--sequence"
      Then the clones reported are:
        | Checkout.swift:3-4, Refund.swift:3-4 |
      When the project is scanned with the options "--sequence --type1"
      Then no clones are reported

    # Each statement is a renamed copy by itself. Together they aren't: price is amount in the first, and currency in
    # the second.
    Scenario: Statements that are each renamed consistently, but not together
      Given the Swift file "Refund.swift":
        """swift
        func refund(_ cart: Cart) -> Bool {
            cart.refunds += 1
            let amount = cart.subtotal(in: currency) * 2
            show(currency, amount, on: screen)
            return true
        }
        """
      When the project is scanned with the options "--sequence"
      Then no clones are reported

  Rule: A copied run is found whatever is next to it

    # Lines 3-5 are the same word for word, and --type1 reports them. The default, which should match all that --type1
    # does and more, reports nothing: the log call next to them has the same structure in both files, so it is taken as
    # part of the run. Its names don't fit the renaming, and then the whole run is dropped, not only that call. The
    # README says --sequence catches a copied run of consecutive statements.
    @wip
    Scenario Outline: A copied run next to a statement that only looks alike
      Given the Swift file "Checkout.swift":
        """swift
        func checkout(_ cart: Cart) {
            <before>
            let price = cart.subtotal * 2
            let label = format(price)
            show(label, price)
            <after>
        }
        """
      And the Swift file "Refund.swift":
        """swift
        func refund(_ order: Order, from cart: Cart) {
            <other before>
            let price = cart.subtotal * 2
            let label = format(price)
            show(label, price)
            <other after>
        }
        """
      When the project is scanned with the options "--sequence --type1"
      Then the clones reported are:
        | Checkout.swift:3-5, Refund.swift:3-5 |
      When the project is scanned with the options "--sequence"
      Then the clones reported are:
        | Checkout.swift:3-5, Refund.swift:3-5 |

      Examples:
        | the log call is | before      | after        | other before       | other after        |
        | before the run  | log(cart)   | cart.close() | log(order)         | order.refunds += 1 |
        | after the run   | cart.lock() | log(price)   | order.refunds += 1 | log(label)         |

  Rule: A run of only imports isn't reported

    Files that use the same modules start with the same imports, and there is nothing to do about it.

    # Without a minimum size, so that it isn't the size that leaves them out.
    Scenario: Two files with the same imports and nothing else in common
      Given the Swift file "Cart.swift":
        """swift
        import Combine
        import Foundation
        import OSLog
        import SwiftUI

        struct Cart {}
        """
      And the Swift file "Order.swift":
        """swift
        import Combine
        import Foundation
        import OSLog
        import SwiftUI

        enum Order {}
        """
      When the project is scanned with the options "--sequence --min-mass 1"
      Then no clones are reported

    Scenario: A run that goes on past the imports is reported, with the imports
      Given the Swift file "Cart.swift":
        """swift
        import Combine
        import Foundation
        import OSLog
        import SwiftUI

        let logger = Logger()
        struct Cart {}
        """
      And the Swift file "Order.swift":
        """swift
        import Combine
        import Foundation
        import OSLog
        import SwiftUI

        let logger = Logger()
        enum Order {}
        """
      When the project is scanned with the options "--sequence"
      Then the clones reported are:
        | Cart.swift:1-6, Order.swift:1-6 |
