//
//  SDKTypes.swift
//  Airwallex
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// Product version. `.github/scripts/update-versions.sh` rewrites this literal.
public enum SDKVersion {
    public static let current = "6.7.0"
}

/// Terminal result of a payment.
public enum PaymentResult: Sendable {
    case success(consentId: String?)
    case inProgress
    case cancel
    case failure(AirwallexError)

    public var error: AirwallexError? {
        if case let .failure(error) = self {
            return error
        }
        return nil
    }

    /// Consent id from a successful payment. Empty strings are treated as no consent.
    public var consentId: String? {
        if case let .success(consentId) = self {
            return consentId.flatMap { $0.isEmpty ? nil : $0 }
        }
        return nil
    }
}

/// Airwallex environment used to resolve the API host.
public enum SDKMode: String, Sendable {
    case staging
    case preview
    case production
}

/// Party that triggers the next payment on a consent. A value this SDK does not recognize is preserved.
public struct NextTriggerBy: Codable, Hashable, Sendable {
    public let rawValue: String

    package init(rawValue: String) {
        self.rawValue = rawValue
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        self.rawValue = try container.decode(String.self)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    public static let customer = NextTriggerBy(rawValue: "customer")
    public static let merchant = NextTriggerBy(rawValue: "merchant")
}

/// Why the merchant triggers the next payment. A value this SDK does not recognize is preserved.
public struct MerchantTriggerReason: Codable, Hashable, Sendable {
    public let rawValue: String

    package init(rawValue: String) {
        self.rawValue = rawValue
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        self.rawValue = try container.decode(String.self)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    public static let installments = MerchantTriggerReason(rawValue: "installments")
    public static let unscheduled = MerchantTriggerReason(rawValue: "unscheduled")
    public static let scheduled = MerchantTriggerReason(rawValue: "scheduled")
}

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
    package static let hostForStaging = "https://api-staging.airwallex.com/"
    package static let hostForProduction = "https://api.airwallex.com/"
    package static let hostForPreview = "https://api.sandbox.airwallex.com/"
    package static let checkoutHostForStaging = "https://checkout-staging.airwallex.com/"
    package static let checkoutHostForProduction = "https://checkout.airwallex.com/"
    package static let checkoutHostForPreview = "https://checkout.sandbox.airwallex.com/"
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

/// Transaction modes sent as `transaction_mode`. A value this SDK does not recognize is preserved.
public struct TransactionMode: Codable, Hashable, Sendable {
    public let rawValue: String

    package init(rawValue: String) {
        self.rawValue = rawValue
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        self.rawValue = try container.decode(String.self)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    public static let oneOff = TransactionMode(rawValue: "oneoff")
    public static let recurring = TransactionMode(rawValue: "recurring")
}

/// Payment method names used by the API.
public enum PaymentMethodKeys {
    public static let card = "card"
    public static let applePay = "applepay"
    public static let wechatPay = "wechatpay"
}

/// Billing fields the card form collects.
public struct RequiredBillingContactFields: OptionSet, Sendable {
    public let rawValue: UInt

    public init(rawValue: UInt) {
        self.rawValue = rawValue
    }

    public static let name = RequiredBillingContactFields(rawValue: 1 << 0)
    public static let email = RequiredBillingContactFields(rawValue: 1 << 1)
    public static let phone = RequiredBillingContactFields(rawValue: 1 << 2)
    public static let address = RequiredBillingContactFields(rawValue: 1 << 3)
    public static let countryCode = RequiredBillingContactFields(rawValue: 1 << 4)
}

/// Card scheme brand. A value this SDK does not recognize is preserved.
public struct CardBrand: Codable, Hashable, Sendable {
    public let rawValue: String

    package init(rawValue: String) {
        switch rawValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "visa":
            self.rawValue = "visa"
        case "amex", "american express":
            self.rawValue = "amex"
        case "mastercard":
            self.rawValue = "mastercard"
        case "discover":
            self.rawValue = "discover"
        case "jcb":
            self.rawValue = "jcb"
        case "diners", "diner", "diners club", "diners club international":
            self.rawValue = "diners"
        case "unionpay", "union pay":
            self.rawValue = "unionpay"
        case "maestro":
            self.rawValue = "maestro"
        default:
            self.rawValue = rawValue
        }
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        self.init(rawValue: try container.decode(String.self))
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    public static let visa = CardBrand(rawValue: "visa")
    public static let amex = CardBrand(rawValue: "amex")
    public static let mastercard = CardBrand(rawValue: "mastercard")
    public static let discover = CardBrand(rawValue: "discover")
    public static let JCB = CardBrand(rawValue: "jcb")
    public static let dinersClub = CardBrand(rawValue: "diners")
    public static let unionPay = CardBrand(rawValue: "unionpay")
    public static let maestro = CardBrand(rawValue: "maestro")

    public static let allAvailable: [CardBrand] = [
        .visa,
        .mastercard,
        .amex,
        .JCB,
        .dinersClub,
        .discover,
        .unionPay,
        .maestro
    ]
}
