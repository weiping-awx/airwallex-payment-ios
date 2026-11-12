//
//  Card.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import Foundation

/// Card information.
public struct Card: Codable, Equatable, Sendable {
    /// Card number.
    public let number: String?
    /// Two digit number representing the card's expiration month.
    public let expiryMonth: String?
    /// Four digit number representing the card's expiration year.
    public let expiryYear: String?
    /// Card holder name. Maximum length is 128.
    public let name: String?
    /// CVC code of this card. Required for all transactions except merchant initiated transactions and network tokenized transactions.
    public let cvc: String?
    /// Last four digits of the card number.
    public let last4: String?
    /// Brand of the card. One of `mastercard`, `visa`, `union pay`, `american express`, `jcb`, `discover`, `diners club international`.
    public let brand: String?
    /// Fingerprint of the card.
    public let fingerprint: String?
    /// Billing information.
    public let billing: ContactInfo?
    /// Type of the number. One of `PAN`, `EXTERNAL_NETWORK_TOKEN`, `AIRWALLEX_NETWORK_TOKEN`.
    public let numberType: String?

    public init(
        number: String? = nil,
        expiryMonth: String? = nil,
        expiryYear: String? = nil,
        name: String? = nil,
        cvc: String? = nil,
        last4: String? = nil,
        brand: String? = nil,
        fingerprint: String? = nil,
        billing: ContactInfo? = nil,
        numberType: String? = nil
    ) {
        self.number = number
        self.expiryMonth = expiryMonth
        self.expiryYear = expiryYear
        self.name = name
        self.cvc = cvc
        self.last4 = last4
        self.brand = brand
        self.fingerprint = fingerprint
        self.billing = billing
        self.numberType = numberType
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(number, forKey: .number)
        try container.encodeIfPresent(expiryMonth, forKey: .expiryMonth)
        try container.encodeIfPresent(expiryYear, forKey: .expiryYear)
        try container.encodeIfPresent(name, forKey: .name)
        try container.encodeIfPresent(cvc, forKey: .cvc)
        try container.encodeIfPresent(billing, forKey: .billing)
    }
}

extension Card {
    package func withCVC(_ cvc: String) -> Card {
        Card(
            number: number,
            expiryMonth: expiryMonth,
            expiryYear: expiryYear,
            name: name,
            cvc: cvc,
            last4: last4,
            brand: brand,
            fingerprint: fingerprint,
            billing: billing,
            numberType: numberType
        )
    }

    package func makeCard() -> AWXCard {
        let value = AWXCard()
        value.number = number
        value.expiryMonth = expiryMonth
        value.expiryYear = expiryYear
        value.name = name
        value.cvc = cvc
        value.last4 = last4
        value.brand = brand
        value.fingerprint = fingerprint
        value.numberType = numberType
        return value
    }

    package init(_ card: AWXCard, billing: ContactInfo? = nil) {
        self.init(
            number: card.number,
            expiryMonth: card.expiryMonth,
            expiryYear: card.expiryYear,
            name: card.name,
            cvc: card.cvc,
            last4: card.last4,
            brand: card.brand,
            fingerprint: card.fingerprint,
            billing: billing,
            numberType: card.numberType
        )
    }
}
