//
//  InternalSDKTypes.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// Kind of text collected by a payment form field.
package enum TextFieldType {
    case `default`
    case firstName
    case lastName
    case email
    case phoneNumber
    case country
    case state
    case city
    case street
    case zipcode
    case cardNumber
    case nameOnCard
    case expires
    case cvc
}

/// Hosts and return URLs used by the SDK.
package enum URLStrings {
    /// Return URL the hosted 3DS page redirects to.
    package static let threeDSReturnURL = "https://www.airwallex.com"
    package static let hostForStaging = "https://checkout-staging.airwallex.com/"
    package static let hostForProduction = "https://checkout.airwallex.com/"
    package static let hostForPreview = "https://checkout.sandbox.airwallex.com/"
}

/// Payment flow values sent as `flow`.
/// API version 2024-02-22 renamed `inapp`, `mweb`, and `webqr` to these values.
package struct PaymentMethodFlow: Codable, Hashable, Sendable {
    package let rawValue: String

    package init(rawValue: String) {
        self.rawValue = rawValue
    }

    package init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        self.rawValue = try container.decode(String.self)
    }

    package func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    package static let app = PaymentMethodFlow(rawValue: "mobile_app")
    package static let web = PaymentMethodFlow(rawValue: "mobile_web")
    package static let qrcode = PaymentMethodFlow(rawValue: "qrcode")
}

package extension Array where Element == CardBrand {
    /// Filters to SDK-supported brands, deduplicates preserving order,
    /// and appends `.maestro` when `.mastercard` is present.
    var normalizedSupportedCardSchemes: [CardBrand] {
        let knownBrands = Set(CardBrand.allAvailable)
        var result = [CardBrand]()
        var seen = Set<CardBrand>()
        for brand in self where knownBrands.contains(brand) {
            if seen.insert(brand).inserted {
                result.append(brand)
            }
        }
        if seen.contains(.mastercard), !seen.contains(.maestro) {
            result.append(.maestro)
        }
        return result
    }
}

/// Checkout button intent sent as `uiOptions.submit_type`. A value this SDK does not recognize is preserved.
package struct SubmitType: Codable, Hashable, Sendable {
    package let rawValue: String

    package init(rawValue: String) {
        self.rawValue = rawValue
    }

    package init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        self.rawValue = try container.decode(String.self)
    }

    package func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    package static let pay = SubmitType(rawValue: "pay")
    package static let book = SubmitType(rawValue: "book")
    package static let subscribe = SubmitType(rawValue: "subscribe")
    package static let save = SubmitType(rawValue: "save")
}

package extension Optional where Wrapped == SubmitType {
    /// This intent when the value is present and recognized, or `nil` when absent or unrecognized.
    var known: SubmitType? {
        guard let self else { return nil }
        switch self.rawValue {
        case SubmitType.pay.rawValue,
             SubmitType.book.rawValue,
             SubmitType.subscribe.rawValue,
             SubmitType.save.rawValue:
            return self
        default:
            return nil
        }
    }
}
