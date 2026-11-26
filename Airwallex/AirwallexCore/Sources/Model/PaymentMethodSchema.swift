//
//  PaymentMethodSchema.swift
//  Airwallex
//
//  Created by Weiping Li on 13/11/26.
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// One transaction mode inside a payment method schema.
public struct PaymentMethodSchema: Decodable, Equatable, Sendable {
    /// `oneoff` or `recurring`. An empty `rawValue` means the payload omitted it.
    public let transactionMode: TransactionMode
    /// Flow this schema applies to.
    public let flow: String?
    /// Fields collected for this mode.
    public let fields: [SchemaField]

    public init(
        transactionMode: TransactionMode,
        flow: String? = nil,
        fields: [SchemaField] = []
    ) {
        self.transactionMode = transactionMode
        self.flow = flow
        self.fields = fields
    }

    private enum CodingKeys: String, CodingKey {
        case transactionMode
        case flow
        case fields
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            transactionMode: try container.decodeIfPresent(TransactionMode.self, forKey: .transactionMode) ?? TransactionMode(rawValue: ""),
            flow: try container.decodeIfPresent(String.self, forKey: .flow),
            fields: try container.decodeIfPresent([SchemaField].self, forKey: .fields) ?? []
        )
    }
}

/// One input described by a payment method schema.
public struct SchemaField: Decodable, Equatable, Sendable {
    /// Field key submitted with the payment method.
    public let name: String
    /// Label shown to the shopper.
    public let displayName: String
    /// UI control. An unrecognized value is preserved.
    public let uiType: UIType
    /// Value type. An unrecognized value is preserved.
    public let type: FieldType
    /// Hidden fields are submitted without a control.
    public let hidden: Bool
    /// Options for list fields.
    public let candidates: [Candidate]
    /// Regex and max-length rules. Nil when the payload omits them.
    public let validations: Validation?

    public init(
        name: String,
        displayName: String = "",
        uiType: UIType = .unknown(""),
        type: FieldType = .unknown(""),
        hidden: Bool = false,
        candidates: [Candidate] = [],
        validations: Validation? = nil
    ) {
        self.name = name
        self.displayName = displayName
        self.uiType = uiType
        self.type = type
        self.hidden = hidden
        self.candidates = candidates
        self.validations = validations
    }

    private enum CodingKeys: String, CodingKey {
        case name
        case displayName
        case uiType
        case type
        case hidden
        case candidates
        case validations
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            name: try container.decodeIfPresent(String.self, forKey: .name) ?? "",
            displayName: try container.decodeIfPresent(String.self, forKey: .displayName) ?? "",
            uiType: try container.decodeIfPresent(UIType.self, forKey: .uiType) ?? .unknown(""),
            type: try container.decodeIfPresent(FieldType.self, forKey: .type) ?? .unknown(""),
            hidden: try container.decodeIfPresent(Bool.self, forKey: .hidden) ?? false,
            candidates: try container.decodeIfPresent([Candidate].self, forKey: .candidates) ?? [],
            validations: try container.decodeIfPresent(Validation.self, forKey: .validations)
        )
    }
}

extension SchemaField {
    /// UI control from the schema payload. A value this SDK does not recognize is preserved.
    public enum UIType: Decodable, Equatable, Sendable, RawRepresentable {
        case text
        case email
        case phone
        case list
        case logoList
        case unknown(String)

        public var rawValue: String {
            switch self {
            case .text: "text"
            case .email: "email"
            case .phone: "phone"
            case .list: "list"
            case .logoList: "logo_list"
            case .unknown(let value): value
            }
        }

        public init?(rawValue: String) {
            switch rawValue {
            case "text": self = .text
            case "email": self = .email
            case "phone": self = .phone
            case "list": self = .list
            case "logo_list": self = .logoList
            default: self = .unknown(rawValue)
            }
        }
    }

    /// Field type from the schema payload. A value this SDK does not recognize is preserved.
    public enum FieldType: Decodable, Equatable, Sendable, RawRepresentable {
        case string
        case enumeration
        case banks
        case unknown(String)

        public var rawValue: String {
            switch self {
            case .string: "string"
            case .enumeration: "enum"
            case .banks: "banks"
            case .unknown(let value): value
            }
        }

        public init?(rawValue: String) {
            switch rawValue {
            case "string": self = .string
            case "enum": self = .enumeration
            case "banks": self = .banks
            default: self = .unknown(rawValue)
            }
        }
    }

    /// Field keys the schema section fills in itself.
    public enum Name {
        public static let flow = "flow"
        public static let osType = "osType"
        public static let countryCode = "country_code"
        public static let shipping = "shipping"
    }

    /// One option in a schema list field.
    public struct Candidate: Decodable, Equatable, Sendable {
        /// Label shown for the option.
        public let displayName: String
        /// Value submitted for the option.
        public let value: String

        public init(displayName: String, value: String) {
            self.displayName = displayName
            self.value = value
        }

        private enum CodingKeys: String, CodingKey {
            case displayName
            case value
        }

        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            self.init(
                displayName: try container.decodeIfPresent(String.self, forKey: .displayName) ?? "",
                value: try container.decodeIfPresent(String.self, forKey: .value) ?? ""
            )
        }
    }

    /// Regex and max-length rules for a schema field.
    public struct Validation: Decodable, Equatable, Sendable {
        /// Pattern the whole value must match.
        public let regex: String?
        /// Maximum character count. Nil when the payload omits it.
        public let max: Int?

        public init(regex: String? = nil, max: Int? = nil) {
            self.regex = regex
            self.max = max
        }
    }
}
