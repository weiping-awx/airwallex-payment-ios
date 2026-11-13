//
//  JSONValue.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// Dynamic `CodingKey` backed by an arbitrary string or integer.
package struct AnyCodingKey: CodingKey {
    package var stringValue: String
    package var intValue: Int?

    package init(_ string: String) {
        self.stringValue = string
        self.intValue = nil
    }

    package init?(stringValue: String) {
        self.stringValue = stringValue
        self.intValue = nil
    }

    package init?(intValue: Int) {
        self.stringValue = "\(intValue)"
        self.intValue = intValue
    }
}

/// Arbitrary JSON value used for dynamic dictionaries in requests and responses.
package enum JSONValue: Codable, Equatable, Sendable {
    case string(String)
    case bool(Bool)
    case int(Int)
    case double(Double)
    case object([String: JSONValue])
    case array([JSONValue])
    case null

    package init?(any value: Any) {
        if value is NSNull {
            self = .null
        } else if let string = value as? String {
            self = .string(string)
        } else if let number = value as? NSNumber {
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                self = .bool(number.boolValue)
            } else if CFNumberIsFloatType(number) {
                self = .double(number.doubleValue)
            } else {
                self = .int(number.intValue)
            }
        } else if let dict = value as? [AnyHashable: Any] {
            var mapped: [String: JSONValue] = [:]
            for (rawKey, rawVal) in dict {
                guard let key = rawKey as? String,
                      let nested = JSONValue(any: rawVal) else {
                    continue
                }
                mapped[key] = nested
            }
            self = .object(mapped)
        } else if let array = value as? [Any] {
            self = .array(array.compactMap { JSONValue(any: $0) })
        } else if let encodable = value as? any Encodable,
                  let data = try? JSONEncoder().encode(encodable),
                  let jsonObject = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) {
            self.init(any: jsonObject)
        } else {
            return nil
        }
    }

    package var rawValue: Any {
        switch self {
        case .string(let value):
            return value
        case .bool(let value):
            return value
        case .int(let value):
            return value
        case .double(let value):
            return value
        case .object(let dict):
            return dict.mapValues(\.rawValue)
        case .array(let array):
            return array.map(\.rawValue)
        case .null:
            return NSNull()
        }
    }

    package init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let bool = try? container.decode(Bool.self) {
            self = .bool(bool)
        } else if let int = try? container.decode(Int.self) {
            self = .int(int)
        } else if let double = try? container.decode(Double.self) {
            self = .double(double)
        } else if let string = try? container.decode(String.self) {
            self = .string(string)
        } else if let object = try? container.decode([String: JSONValue].self) {
            self = .object(object)
        } else if let array = try? container.decode([JSONValue].self) {
            self = .array(array)
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unsupported JSON value.")
        }
    }

    package func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value):
            try container.encode(value)
        case .bool(let value):
            try container.encode(value)
        case .int(let value):
            try container.encode(value)
        case .double(let value):
            try container.encode(value)
        case .object(let value):
            try container.encode(value)
        case .array(let value):
            try container.encode(value)
        case .null:
            try container.encodeNil()
        }
    }

    /// Encodes this value while routing object keys through `encoder`'s `keyEncodingStrategy`.
    package func encodeWithKeyStrategy(to encoder: any Encoder) throws {
        switch self {
        case .object(let dict):
            var container = encoder.container(keyedBy: AnyCodingKey.self)
            for (key, value) in dict {
                try value.encodeWithKeyStrategy(to: container.superEncoder(forKey: AnyCodingKey(key)))
            }
        case .array(let array):
            var container = encoder.unkeyedContainer()
            for element in array {
                try element.encodeWithKeyStrategy(to: container.superEncoder())
            }
        case .string, .bool, .int, .double, .null:
            try encode(to: encoder)
        }
    }
}

package extension JSONEncoder.KeyEncodingStrategy {
    static var convertToCamelCase: JSONEncoder.KeyEncodingStrategy {
        .custom { codingPath in
            guard let last = codingPath.last else {
                return AnyCodingKey("")
            }
            if last.intValue != nil {
                return last
            }
            return AnyCodingKey(last.stringValue.snakeToCamelCase)
        }
    }
}

private extension String {
    var snakeToCamelCase: String {
        guard contains("_") else { return self }
        let parts = split(separator: "_", omittingEmptySubsequences: true)
        guard let first = parts.first else { return self }
        let rest = parts.dropFirst().map { part in
            part.prefix(1).uppercased() + part.dropFirst()
        }
        return String(first) + rest.joined()
    }
}
