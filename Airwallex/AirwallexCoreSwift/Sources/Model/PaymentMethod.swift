//
//  PaymentMethod.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import Foundation

/// The Payment Method to use for the Payment Intent or stored on a Payment Consent.
public struct PaymentMethod: Codable, Equatable, @unchecked Sendable {
    /// Type of the Payment Method (for example `card`, `applepay`, `wechatpay`).
    public let type: String
    /// The unique identifier of the payment method.
    public let id: String?
    /// Customer id.
    public let customerId: String?
    /// Card information. This must be provided if `type` is set to `card`.
    public let card: Card?
    /// Method-specific information encoded under the key matching `type`.
    public let additionalParams: [String: Any]?

    public init(
        type: String,
        id: String? = nil,
        customerId: String? = nil,
        card: Card? = nil,
        additionalParams: [String: Any]? = nil
    ) {
        self.type = type
        self.id = id
        self.customerId = customerId
        self.card = card
        self.additionalParams = additionalParams
    }

    private enum CodingKeys: String, CodingKey {
        case type
        case id
        case customerId
        case card
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        type = try container.decode(String.self, forKey: .type)
        id = try container.decodeIfPresent(String.self, forKey: .id)
        customerId = try container.decodeIfPresent(String.self, forKey: .customerId)
        card = try container.decodeIfPresent(Card.self, forKey: .card)
        additionalParams = nil
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: AnyCodingKey.self)
        if !type.isEmpty {
            try container.encode(type, forKey: AnyCodingKey("type"))
        }
        try container.encodeIfPresent(id, forKey: AnyCodingKey("id"))
        try container.encodeIfPresent(customerId, forKey: AnyCodingKey("customerId"))
        try container.encodeIfPresent(card, forKey: AnyCodingKey("card"))
        if !type.isEmpty, let additionalParams, let jsonValue = JSONValue(any: additionalParams) {
            try jsonValue.encodeWithKeyStrategy(to: container.superEncoder(forKey: AnyCodingKey(type)))
        }
    }

    public static func == (lhs: PaymentMethod, rhs: PaymentMethod) -> Bool {
        lhs.type == rhs.type
            && lhs.id == rhs.id
            && lhs.customerId == rhs.customerId
            && lhs.card == rhs.card
            && lhs.additionalParams.flatMap(JSONValue.init(any:)) == rhs.additionalParams.flatMap(JSONValue.init(any:))
    }
}

extension PaymentMethod {
    package init(_ method: AWXPaymentMethod) {
        let billing = method.billing.map(ContactInfo.init)
        self.init(
            type: method.type,
            id: method.id,
            customerId: method.customerId,
            card: method.card.map { Card($0, billing: billing) },
            additionalParams: method.additionalParams as? [String: Any]
        )
    }
}
