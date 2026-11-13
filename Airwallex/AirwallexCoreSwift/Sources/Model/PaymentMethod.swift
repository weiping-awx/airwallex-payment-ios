//
//  PaymentMethod.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// The Payment Method to use for the Payment Intent or stored on a Payment Consent.
public struct PaymentMethod: Codable, Equatable, @unchecked Sendable {
    /// Type of the Payment Method (for example `card`, `applepay`, `wechatpay`).
    public let type: String
    /// The unique identifier of the payment method.
    public let id: String?
    /// Card information. Present when `type` is `card`.
    public let card: Card?
    /// Method-specific information encoded under the key matching `type`.
    public let additionalParams: [String: Any]?

    public init(
        type: String,
        id: String? = nil,
        card: Card? = nil,
        additionalParams: [String: Any]? = nil
    ) {
        self.type = type
        self.id = id
        self.card = card
        self.additionalParams = additionalParams
    }

    private enum CodingKeys: String, CodingKey {
        case type
        case id
        case card
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        type = try container.decode(String.self, forKey: .type)
        id = try container.decodeIfPresent(String.self, forKey: .id)
        card = try container.decodeIfPresent(Card.self, forKey: .card)
        additionalParams = nil
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: AnyCodingKey.self)
        if !type.isEmpty {
            try container.encode(type, forKey: AnyCodingKey("type"))
        }
        try container.encodeIfPresent(id, forKey: AnyCodingKey("id"))
        try container.encodeIfPresent(card, forKey: AnyCodingKey("card"))
        if !type.isEmpty, let additionalParams, let jsonValue = JSONValue(any: additionalParams) {
            try jsonValue.encodeWithKeyStrategy(to: container.superEncoder(forKey: AnyCodingKey(type)))
        }
    }

    public static func == (lhs: PaymentMethod, rhs: PaymentMethod) -> Bool {
        lhs.type == rhs.type
            && lhs.id == rhs.id
            && lhs.card == rhs.card
            && lhs.additionalParams.flatMap(JSONValue.init(any:)) == rhs.additionalParams.flatMap(JSONValue.init(any:))
    }
}

extension PaymentMethod {
    package func appendingAdditionalParams(_ params: [String: Any]) -> PaymentMethod {
        var merged = additionalParams ?? [:]
        merged.merge(params) { _, new in new }
        return PaymentMethod(
            type: type,
            id: id,
            card: card,
            additionalParams: merged
        )
    }
}
