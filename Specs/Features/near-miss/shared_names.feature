Feature: Code of one shape is a near copy only if it names the same things, and is distinctive enough to compare
  --type3 compares shapes, and unrelated code often has the same shape. Two options leave such pairs out. Near copies
  must have at least --min-identifier-overlap of their names in common, 0.25 unless it is given. And a construct is
  only compared if it is distinctive enough, by --min-distinctiveness, 1.55 unless it is given. 0 turns either off.

  A name is any identifier: of a type, a function, a property, a variable or a label. Each counts once, however often it
  is used.

  Rule: Near copies have names in common

    Scenario: Two models of one shape that name different things
      Given the Swift file "Invoice.swift":
        """swift
        struct Invoice {
            let number: Int
            let customer: String
            let total: Double

            func summary() -> String {
                return format(number, customer, total)
            }
        }
        """
      And the Swift file "Recipe.swift":
        """swift
        struct Recipe {
            let servings: Int
            let title: String
            let rating: Double
            let author: String

            func card() -> String {
                return render(servings, title, rating)
            }
        }
        """
      When the project is scanned with the options "--type3"
      Then no clones are reported
      When the project is scanned with the options "--type3 --min-identifier-overlap 0"
      Then the clones reported are:
        | Invoice.swift:1-9, Recipe.swift:1-10 |

    Scenario: A copy with a line added and some names changed keeps enough of them
      Given the Swift file "Cart.swift":
        """swift
        func total(of prices: [Int], tax: Int) -> Int {
            var sum = 0
            for price in prices {
                sum += price * tax
            }
            return sum
        }
        """
      And the Swift file "Order.swift":
        """swift
        func amount(of prices: [Int], tax: Int) -> Int {
            var result = 0
            for price in prices {
                result += price * tax
                record(price)
            }
            return result
        }
        """
      When the project is scanned with the options "--type3"
      Then the clones reported are:
        | Cart.swift:1-7, Order.swift:1-8 |
      When the project is scanned with the options "--type3 --min-identifier-overlap 0.8"
      Then no clones are reported

    # Contact has enough names in common with each of the others, but they have only String in common with each other.
    # A clone's copies are gathered from the largest down, so Person is listed with Contact, and Address is left over,
    # though it would be listed with Contact if Person weren't there.
    Scenario: Every two copies in a clone have names in common
      Given the Swift file "Contact.swift":
        """swift
        struct Contact {
            let name: String
            let email: String
            let phone: String
            let street: String
            let city: String
            let country: String
        }
        """
      And the Swift file "Person.swift":
        """swift
        struct Person {
            let name: String
            let email: String
            let phone: String
            let nickname: String
            let birthplace: String
        }
        """
      And the Swift file "Address.swift":
        """swift
        struct Address {
            let street: String
            let city: String
            let country: String
            let postcode: String
        }
        """
      When the project is scanned with the options "--type3 --similarity 0.7"
      Then the clones reported are:
        | Contact.swift:1-8, Person.swift:1-7 |
      When the project is scanned with the options "--type3 --similarity 0.7 --min-identifier-overlap 0"
      Then the clones reported are:
        | Address.swift:1-6, Contact.swift:1-8, Person.swift:1-7 |

  Rule: A name used in most files counts for less

    User and Song have id, name, Int and String in common, 4 of their 11 names.

    Background:
      Given the Swift file "User.swift":
        """swift
        struct User {
            let id: Int
            let name: String
            let email: String
            let age: Int
        }
        """
      And the Swift file "Song.swift":
        """swift
        struct Song {
            let id: Int
            let name: String
            let artist: String
            let album: String
            let genre: String
        }
        """

    Scenario: The names two files have in common turn up in the others too
      Given the Swift file "Fee.swift":
        """swift
        struct Fee {
            let price: Money
            let tax: Rate
        }
        """
      And the Swift file "Team.swift":
        """swift
        struct Team {
            let coach: Coach
            let ground: Stadium
        }
        """
      When the project is scanned with the options "--type3"
      Then the clones reported are:
        | Song.swift:1-7, User.swift:1-6 |
      When "Fee.swift" is changed to:
        """swift
        struct Fee {
            let id: Int
            let name: String
        }
        """
      And "Team.swift" is changed to:
        """swift
        struct Team {
            let id: Int
            let name: String
        }
        """
      And the project is scanned with the options "--type3"
      Then no clones are reported

    # 4 names of 11 is more than 0.3. But the two files themselves count, so in a scan of just these two a name they
    # have in common is in every file, and counts for less than any other. --help says "share of distinct identifiers",
    # and nothing of weights. Should the pair's own files count?
    @undecided
    Scenario: In a project of two files, the names they have in common count for least
      When the project is scanned with the options "--type3 --min-identifier-overlap 0.3"
      Then no clones are reported
      When the project is scanned with the options "--type3 --min-identifier-overlap 0.2"
      Then the clones reported are:
        | Song.swift:1-7, User.swift:1-6 |

  Rule: Runs that --sequence finds have names in common too

    Scenario: A list of constants isn't a copy of itself
      Given the Swift file "Limits.swift":
        """swift
        enum Limits {
            static let retries = 3
            static let timeout = 30
            static let pageSize = 50
            static let depth = 8
        }
        """
      When the project is scanned with the options "--sequence"
      Then no clones are reported
      When the project is scanned with the options "--sequence --min-identifier-overlap 0"
      Then the clones reported are:
        | Limits.swift:2-3, Limits.swift:4-5 |

    Scenario: Copied lines have all their names in common, so they pass the highest overlap
      Given the Swift file "Cart.swift":
        """swift
        func pay(for cart: Cart) {
            let total = cart.items.sum()
            let tax = total * rate
            print(tax)
        }
        """
      And the Swift file "Order.swift":
        """swift
        func refund(_ cart: Order) {
            let total = cart.items.sum()
            let tax = total * rate
        }
        """
      When the project is scanned with the options "--sequence --min-identifier-overlap 1"
      Then the clones reported are:
        | Cart.swift:2-3, Order.swift:2-3 |

    Scenario: The same names count for less in the runs --sequence finds
      Given the Swift file "Song.swift":
        """swift
        struct Song {
            let id: String
            var name: String?
            let artist = ""
            var album: [String] = []
        }
        """
      And the Swift file "User.swift":
        """swift
        struct User {
            let id: String
            var name: String?
            let email = ""
            var city: [String] = []
        }
        """
      And the Swift file "Fee.swift":
        """swift
        func fee(price: Money) {}
        """
      And the Swift file "Team.swift":
        """swift
        func team(coach: Coach) {}
        """
      When the project is scanned with the options "--sequence --min-identifier-overlap 0.3"
      Then the clones reported are:
        | Song.swift:2-5, User.swift:2-5 |
      When "Fee.swift" is changed to:
        """swift
        func fee(id: String, name: String) {}
        """
      And "Team.swift" is changed to:
        """swift
        func team(id: String, name: String) {}
        """
      And the project is scanned with the options "--sequence --min-identifier-overlap 0.3"
      Then no clones are reported

    # The two copied lines are lost once the line after them has the same shape in both files. Only the longest run of
    # one shape is checked, all three lines, and the third has too many names of its own. The README says that runs
    # with too few names in common aren't reported, but these two lines have all of theirs in common.
    @wip
    Scenario: Copied lines are still reported when lines of one shape follow them
      Given the Swift file "Cart.swift":
        """swift
        func pay(for cart: Cart) {
            let total = cart.items.sum()
            let tax = total * rate
            screen.show(thanks, name, points, coupon, hours)
        }
        """
      And the Swift file "Order.swift":
        """swift
        func refund(_ cart: Order) {
            let total = cart.items.sum()
            let tax = total * rate
        }
        """
      When the project is scanned with the options "--sequence"
      Then the clones reported are:
        | Cart.swift:2-3, Order.swift:2-3 |
      When "Order.swift" is changed to:
        """swift
        func refund(_ cart: Order) {
            let total = cart.items.sum()
            let tax = total * rate
            mailer.send(letter, address, stamp, parcel, courier)
        }
        """
      And the project is scanned with the options "--sequence"
      Then the clones reported are:
        | Cart.swift:2-3, Order.swift:2-3 |

  Rule: A renamed copy needs no names in common

    Scenario: --type2 matches a copy with every name changed, whatever the overlap asked for
      Given the Swift file "Cart.swift":
        """swift
        func fee(for price: Int) -> Int {
            let base = price * 2
            return log(base, price)
        }
        """
      And the Swift file "Garden.swift":
        """swift
        func water(on plants: Double) -> Double {
            let litres = plants * 7
            return pour(litres, plants)
        }
        """
      When the project is scanned with the options "--type2 --min-identifier-overlap 1"
      Then the clones reported are:
        | Cart.swift:1-4, Garden.swift:1-4 |
      When the project is scanned with the options "--sequence --min-identifier-overlap 0"
      Then the clones reported are:
        | Cart.swift:2-3, Garden.swift:2-3 |
      When the project is scanned with the options "--sequence"
      Then no clones are reported

  Rule: In a scan of 30 constructs or more, one made mostly of what the others are made of isn't compared

    Each kind of syntax weighs 1 if every construct has it, and more the fewer do. The average over a construct is how
    distinctive it is, so 1 is a construct with nothing of its own. Only constructs of --min-mass nodes over --min-lines
    lines are counted, and a function outside a type counts twice, as a statement of the file and as a function. The 15
    functions here make 30 with --min-lines 1.

    Background:
      Given the Swift file "Cart.swift":
        """swift
        func total(_ price: Double, _ tax: Double) -> Double {
            return price + tax
        }
        """
      And the Swift file "Order.swift":
        """swift
        func total(_ price: Double, _ tax: Double, _ tip: Double) -> Double {
            return price + tax + tip
        }
        """
      And the Swift file "Units.swift":
        """swift
        func inches(_ length: Double) -> Double { return length / 2.54 }
        func feet(_ height: Double) -> Double { return height / 30.48 }
        func miles(_ distance: Double) -> Double { return distance / 1.609 }
        func pounds(_ weight: Double) -> Double { return weight * 2.205 }
        func ounces(_ mass: Double) -> Double { return mass * 35.27 }
        func pints(_ volume: Double) -> Double { return volume * 2.113 }
        func gallons(_ liquid: Double) -> Double { return liquid / 3.785 }
        func acres(_ area: Double) -> Double { return area * 2.471 }
        func knots(_ speed: Double) -> Double { return speed / 1.852 }
        func calories(_ energy: Double) -> Double { return energy / 4.184 }
        func horsepower(_ power: Double) -> Double { return power / 745.7 }
        func atmospheres(_ pressure: Double) -> Double { return pressure / 101.3 }
        """
      And the Swift file "Space.swift":
        """swift
        func parsecs(_ span: Double) -> Double { return span / 30.86 }
        """

    Scenario Outline: A near copy that is a plain function among plain functions
      When the project is scanned with the options "--type3 --min-lines 1"
      Then no clones are reported
      When the project is scanned with the options "--type3 <options>"
      Then the clones reported are:
        | Cart.swift:1-3, Order.swift:1-3 |

      Examples:
        | reported when                        | options                               |
        | the option is off                    | --min-lines 1 --min-distinctiveness 0 |
        | every kind of syntax counts the same | --min-lines 1 --uniform-weighting     |
        | there are 28 constructs              | --min-lines 1 --exclude Space.swift   |
        | the one-line functions are too short | --min-lines 2                         |

    # A struct on one line counts once, so there is one construct fewer than with a function.
    Scenario: 29 constructs are too few for it to matter
      When "Space.swift" is changed to:
        """swift
        struct Span { let parsecs: Double; let metres: Double }
        """
      And the project is scanned with the options "--type3 --min-lines 1"
      Then the clones reported are:
        | Cart.swift:1-3, Order.swift:1-3 |

    Scenario: A construct made only of what every other one is made of has a distinctiveness of 1
      When the project is scanned with the options "--type3 --min-lines 1 --min-distinctiveness 1"
      Then the clones reported are:
        | Cart.swift:1-3, Order.swift:1-3 |
      When the project is scanned with the options "--type3 --min-lines 1 --min-distinctiveness 1.1"
      Then no clones are reported

    # A loop is rarer than a return here, but not by enough: the average is over 1.2 and under 1.55.
    Scenario: A near copy with a loop and nothing else
      Given the Swift file "Login.swift":
        """swift
        func greet(_ users: [User]) {
            for user in users {
                welcome(user)
            }
        }
        """
      And the Swift file "Signup.swift":
        """swift
        func greet(_ users: [User]) {
            for user in users {
                welcome(user)
                track(user)
            }
        }
        """
      And the Swift file "Shop.swift":
        """swift
        func clear(_ carts: [Cart]) {
            for cart in carts where cart.isOld {
                remove(cart)
            }
        }
        func open(_ door: Door?) {
            guard let door else { return }
            unlock(door)
        }
        """
      When the project is scanned with the options "--type3 --min-lines 1 --similarity 0.8"
      Then no clones are reported
      When the project is scanned with the options "--type3 --min-lines 1 --similarity 0.8 --min-distinctiveness 1.2"
      Then the clones reported are:
        | Login.swift:1-5, Signup.swift:1-6 |

    Scenario: A near copy with a guard and a loop, which the other functions don't have
      Given the Swift file "Login.swift":
        """swift
        func greet(_ users: [User]?) {
            guard let users else { return }
            for user in users where user.isNew {
                welcome(user)
            }
        }
        """
      And the Swift file "Signup.swift":
        """swift
        func greet(_ users: [User]?) {
            guard let users else { return }
            for user in users where user.isNew {
                welcome(user)
                track(user)
            }
        }
        """
      When the project is scanned with the options "--type3 --min-lines 1"
      Then the clones reported are:
        | Login.swift:1-6, Signup.swift:1-7 |

    Scenario: An exact copy is reported however plain it is
      Given the Swift file "Refund.swift":
        """swift
        func total(_ price: Double, _ tax: Double) -> Double {
            return price + tax
        }
        """
      When the project is scanned with the options "--type1 --min-lines 1 --min-distinctiveness 1.55"
      Then the clones reported are:
        | Cart.swift:1-3, Refund.swift:1-3 |
