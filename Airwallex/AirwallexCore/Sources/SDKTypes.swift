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
public enum NextTriggerBy: Codable, Equatable, Sendable, RawRepresentable {
    case customer
    case merchant
    case unknown(String)

    public var rawValue: String {
        switch self {
        case .customer: "customer"
        case .merchant: "merchant"
        case .unknown(let value): value
        }
    }

    public init?(rawValue: String) {
        switch rawValue {
        case "customer": self = .customer
        case "merchant": self = .merchant
        default: self = .unknown(rawValue)
        }
    }
}

/// Why the merchant triggers the next payment. A value this SDK does not recognize is preserved.
public enum MerchantTriggerReason: Codable, Hashable, Sendable, RawRepresentable {
    case installments
    case unscheduled
    case scheduled
    case unknown(String)

    public var rawValue: String {
        switch self {
        case .installments: "installments"
        case .unscheduled: "unscheduled"
        case .scheduled: "scheduled"
        case .unknown(let value): value
        }
    }

    public init?(rawValue: String) {
        switch rawValue {
        case "installments": self = .installments
        case "unscheduled": self = .unscheduled
        case "scheduled": self = .scheduled
        default: self = .unknown(rawValue)
        }
    }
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
package enum PaymentMethodFlow {
    package static let app = "mobile_app"
    package static let web = "mobile_web"
    package static let qrcode = "qrcode"
}

/// Transaction modes sent as `transaction_mode`. A value this SDK does not recognize is preserved.
public enum TransactionMode: Codable, Hashable, Sendable, RawRepresentable {
    case oneOff
    case recurring
    case unknown(String)

    public var rawValue: String {
        switch self {
        case .oneOff: "oneoff"
        case .recurring: "recurring"
        case .unknown(let value): value
        }
    }

    public init?(rawValue: String) {
        switch rawValue {
        case "oneoff": self = .oneOff
        case "recurring": self = .recurring
        default: self = .unknown(rawValue)
        }
    }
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
public enum CardBrand: Codable, Hashable, Sendable, RawRepresentable {
    case visa
    case amex
    case mastercard
    case discover
    case JCB
    case dinersClub
    case unionPay
    case maestro
    case unknown(String)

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

    public var rawValue: String {
        switch self {
        case .visa: "visa"
        case .amex: "amex"
        case .mastercard: "mastercard"
        case .discover: "discover"
        case .JCB: "jcb"
        case .dinersClub: "diners"
        case .unionPay: "unionpay"
        case .maestro: "maestro"
        case .unknown(let value): value
        }
    }

    public init(rawValue: String) {
        switch rawValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "visa":
            self = .visa
        case "amex", "american express":
            self = .amex
        case "mastercard":
            self = .mastercard
        case "discover":
            self = .discover
        case "jcb":
            self = .JCB
        case "diners", "diner", "diners club", "diners club international":
            self = .dinersClub
        case "unionpay", "union pay":
            self = .unionPay
        case "maestro":
            self = .maestro
        default:
            self = .unknown(rawValue)
        }
    }
}
