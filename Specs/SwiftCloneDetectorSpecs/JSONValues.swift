//
//  JSONValues.swift
//  SwiftCloneDetectorSpecs
//
//  Looks up single values in a JSON document, so a feature can say what a program
//  that reads it finds, without the whole document.
//

import Foundation
import Gherkin

struct JSONValues {
    private enum Value: Decodable {
        case object([String: Self])
        case list([Self])
        case text(String)
        case whole(Int)
        case fraction(Double)
        case flag(Bool)
        case null

        init(from decoder: any Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let object = try? container.decode([String: Self].self) {
                self = .object(object)
            } else if let list = try? container.decode([Self].self) {
                self = .list(list)
            } else if container.decodeNil() {
                self = .null
            } else if let flag = try? container.decode(Bool.self) {
                self = .flag(flag)
            } else if let text = try? container.decode(String.self) {
                self = .text(text)
            } else if let whole = try? container.decode(Int.self) {
                self = .whole(whole)
            } else {
                self = .fraction(try container.decode(Double.self))
            }
        }

        /// The value under the key `part`, or at that place in a list.
        func next(_ part: String) -> Self? {
            switch self {
            case let .object(values):
                return values[part]

            case let .list(values):
                return Int(part).flatMap { values.indices.contains($0) ? values[$0] : nil }

            case .text, .whole, .fraction, .flag, .null:
                return nil
            }
        }
    }

    private let root: Value
    private let source: String

    /// `source` names the document in a failure, such as "What the tool printed".
    init(_ text: String, source: String) throws {
        guard let value = try? JSONDecoder().decode(Value.self, from: Data(text.utf8)) else {
            throw StepFailure("\(source) isn't JSON:\n\(text)")
        }
        root = value
        self.source = source
    }

    /// The value at `path`, whose parts are the keys and the places in a list,
    /// such as `clones.0.mass`. A list is given by its length, as `2 items`.
    func text(at path: String) throws -> String {
        let value = try path.split(separator: ".").map(String.init).reduce(root) { value, part in
            guard let next = value.next(part) else {
                throw StepFailure("\(source) has no \"\(path)\": there is no \"\(part)\".")
            }
            return next
        }
        switch value {
        case let .list(values):
            return values.count == 1 ? "1 item" : "\(values.count) items"

        case let .text(text):
            return text

        case let .whole(number):
            return "\(number)"

        case let .fraction(number):
            return "\(number)"

        case let .flag(flag):
            return "\(flag)"

        case .null:
            return "null"

        case .object:
            throw StepFailure("\"\(path)\" holds other values: name one of them.")
        }
    }
}
