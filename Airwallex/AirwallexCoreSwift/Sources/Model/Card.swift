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
    /// Bank identify number of this card.
    public let bin: String?
    /// Last four digits of the card number.
    public let last4: String?
    /// Brand of the card. One of `mastercard`, `visa`, `union pay`, `american express`, `jcb`, `discover`, `diners club international`.
    public let brand: String?
    /// Country code of the card issuer.
    public let issuerCountryCode: String?
    /// Funding type of the card.
    public let cardType: String?
    /// Fingerprint of the card.
    public let fingerprint: String?
    /// Billing information.
    public let billing: ContactInfo?
    /// Issuer name.
    public let issuerName: String?
    /// A boolean field referring whether the card is commercial or not.
    public let isCommercial: Bool?
    /// Type of the number. One of `PAN`, `EXTERNAL_NETWORK_TOKEN`, `AIRWALLEX_NETWORK_TOKEN`.
    public let numberType: String?

    public init(
        number: String? = nil,
        expiryMonth: String? = nil,
        expiryYear: String? = nil,
        name: String? = nil,
        cvc: String? = nil,
        bin: String? = nil,
        last4: String? = nil,
        brand: String? = nil,
        issuerCountryCode: String? = nil,
        cardType: String? = nil,
        fingerprint: String? = nil,
        billing: ContactInfo? = nil,
        issuerName: String? = nil,
        isCommercial: Bool? = nil,
        numberType: String? = nil
    ) {
        self.number = number
        self.expiryMonth = expiryMonth
        self.expiryYear = expiryYear
        self.name = name
        self.cvc = cvc
        self.bin = bin
        self.last4 = last4
        self.brand = brand
        self.issuerCountryCode = issuerCountryCode
        self.cardType = cardType
        self.fingerprint = fingerprint
        self.billing = billing
        self.issuerName = issuerName
        self.isCommercial = isCommercial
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
    package func makeCard() -> AWXCard {
        let value = AWXCard()
        value.number = number
        value.expiryMonth = expiryMonth
        value.expiryYear = expiryYear
        value.name = name
        value.cvc = cvc
        value.bin = bin
        value.last4 = last4
        value.brand = brand
        value.country = issuerCountryCode
        value.funding = cardType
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
            bin: card.bin,
            last4: card.last4,
            brand: card.brand,
            fingerprint: card.fingerprint,
            billing: billing,
            numberType: card.numberType
        )
    }
}
