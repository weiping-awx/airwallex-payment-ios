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
    /// Type of card number stored on a saved payment method. A value this SDK does not recognize is preserved.
    public enum NumberType: Codable, Equatable, Sendable, RawRepresentable {
        /// Primary Account Number. Consent payments with PAN require CVC verification.
        case pan
        /// External network token. Consent payments do not require CVC verification.
        case externalNetworkToken
        /// Airwallex network token. Consent payments do not require CVC verification.
        case airwallexNetworkToken
        /// A number type this SDK does not recognize.
        case unknown(String)

        public var rawValue: String {
            switch self {
            case .pan: "PAN"
            case .externalNetworkToken: "EXTERNAL_NETWORK_TOKEN"
            case .airwallexNetworkToken: "AIRWALLEX_NETWORK_TOKEN"
            case .unknown(let value): value
            }
        }

        public init?(rawValue: String) {
            switch rawValue {
            case "PAN": self = .pan
            case "EXTERNAL_NETWORK_TOKEN": self = .externalNetworkToken
            case "AIRWALLEX_NETWORK_TOKEN": self = .airwallexNetworkToken
            default: self = .unknown(rawValue)
            }
        }
    }

    /// Card number.
    public let number: String?
    /// Two digit number representing the card's expiration month.
    public let expiryMonth: String?
    /// Four digit number representing the card's expiration year.
    public let expiryYear: String?
    /// CVC code of this card. Required for all transactions except merchant initiated transactions and network tokenized transactions.
    public let cvc: String?
    /// Card holder name. Maximum length is 128.
    public let name: String?
    /// Last four digits of the card number.
    public let last4: String?
    /// Brand of the card. One of `mastercard`, `visa`, `union pay`, `american express`, `jcb`, `discover`, `diners club international`.
    public let brand: String?
    /// Fingerprint of the card.
    public let fingerprint: String?
    /// Billing information.
    public let billing: ContactInfo?
    /// Type of the number. One of `PAN`, `EXTERNAL_NETWORK_TOKEN`, `AIRWALLEX_NETWORK_TOKEN`.
    public let numberType: NumberType?

    public init(
        number: String? = nil,
        expiryMonth: String? = nil,
        expiryYear: String? = nil,
        cvc: String? = nil,
        name: String? = nil,
        last4: String? = nil,
        brand: String? = nil,
        fingerprint: String? = nil,
        billing: ContactInfo? = nil,
        numberType: NumberType? = nil
    ) {
        self.number = number
        self.expiryMonth = expiryMonth
        self.expiryYear = expiryYear.map { year in
            year.count == 2 && year.allSatisfy(\.isNumber) ? "20\(year)" : year
        }
        self.cvc = cvc
        self.name = name
        self.last4 = last4
        self.brand = brand
        self.fingerprint = fingerprint
        self.billing = billing
        self.numberType = numberType
    }

    private enum CodingKeys: String, CodingKey {
        case number
        case expiryMonth
        case expiryYear
        case cvc
        case name
        case bin
        case last4
        case brand
        case fingerprint
        case billing
        case numberType
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let number = try container.decodeIfPresent(String.self, forKey: .number)
        let expiryMonth = try container.decodeIfPresent(String.self, forKey: .expiryMonth)
        let expiryYear = try container.decodeIfPresent(String.self, forKey: .expiryYear)
        let cvc = try container.decodeIfPresent(String.self, forKey: .cvc)
        let name = try container.decodeIfPresent(String.self, forKey: .name)
        let bin = try container.decodeIfPresent(String.self, forKey: .bin)
        let last4 = try container.decodeIfPresent(String.self, forKey: .last4)
        var brand = try container.decodeIfPresent(String.self, forKey: .brand)
        let fingerprint = try container.decodeIfPresent(String.self, forKey: .fingerprint)
        let billing = try container.decodeIfPresent(ContactInfo.self, forKey: .billing)
        let numberType = try container.decodeIfPresent(NumberType.self, forKey: .numberType)

        // The API reports Maestro cards under the Mastercard brand; correct it locally from the BIN.
        if let currentBrand = brand,
           currentBrand.caseInsensitiveCompare(AWXCardBrand.mastercard.rawValue) == .orderedSame,
           let bin, !bin.isEmpty {
            let detectedBrand = AWXCardValidator.shared().brand(forCardNumber: bin)
            if detectedBrand.type == .maestro {
                brand = AWXCardBrand.maestro.rawValue
            }
        }

        self.init(
            number: number,
            expiryMonth: expiryMonth,
            expiryYear: expiryYear,
            cvc: cvc,
            name: name,
            last4: last4,
            brand: brand,
            fingerprint: fingerprint,
            billing: billing,
            numberType: numberType
        )
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(number, forKey: .number)
        try container.encodeIfPresent(expiryMonth, forKey: .expiryMonth)
        try container.encodeIfPresent(expiryYear, forKey: .expiryYear)
        try container.encodeIfPresent(cvc, forKey: .cvc)
        try container.encodeIfPresent(name, forKey: .name)
        try container.encodeIfPresent(billing, forKey: .billing)
    }
}

extension Card {
    package func withCVC(_ cvc: String) -> Card {
        Card(
            number: number,
            expiryMonth: expiryMonth,
            expiryYear: expiryYear,
            cvc: cvc,
            name: name,
            last4: last4,
            brand: brand,
            fingerprint: fingerprint,
            billing: billing,
            numberType: numberType
        )
    }

    package func withBilling(_ billing: ContactInfo?) -> Card {
        Card(
            number: number,
            expiryMonth: expiryMonth,
            expiryYear: expiryYear,
            cvc: cvc,
            name: name,
            last4: last4,
            brand: brand,
            fingerprint: fingerprint,
            billing: billing,
            numberType: numberType
        )
    }
}
