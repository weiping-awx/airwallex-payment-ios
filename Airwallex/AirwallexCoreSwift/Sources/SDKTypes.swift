//
//  SDKTypes.swift
//  Airwallex
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// Terminal result of a payment.
public enum PaymentResult {
    case success(consentId: String?)
    case inProgress
    case cancel
    case failure(Error)

    public var error: Error? {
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
public enum SDKMode: String {
    case demo
    case staging
    case production
    case preview
}

/// Party that triggers the next payment on a consent.
public enum NextTriggerBy: String, Encodable {
    case customer
    case merchant
}

extension NextTriggerBy: Decodable {
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        guard let value = NextTriggerBy(rawValue: raw) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unknown nextTriggeredBy value."
            )
        }
        self = value
    }
}

/// Why the merchant triggers the next payment. `.undefined` is omitted from the API payload.
public enum MerchantTriggerReason: String, Encodable {
    case undefined
    case installments
    case unscheduled
    case scheduled
}

/// Kind of text collected by a payment form field.
public enum TextFieldType {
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
    package static let hostForDemo = "https://api-demo.airwallex.com/"
    package static let hostForStaging = "https://api-staging.airwallex.com/"
    package static let hostForProduction = "https://api.airwallex.com/"
    package static let hostForPreview = "https://api.sandbox.airwallex.com/"
    package static let checkoutHostForDemo = "https://checkout-demo.airwallex.com/"
    package static let checkoutHostForStaging = "https://checkout-staging.airwallex.com/"
    package static let checkoutHostForProduction = "https://checkout.airwallex.com/"
    package static let checkoutHostForPreview = "https://checkout.sandbox.airwallex.com/"
}

/// Payment flow values sent as `flow`.
/// API version 2024-02-22 renamed `inapp`, `mweb`, and `webqr` to these values.
public enum PaymentMethodFlow {
    public static let app = "mobile_app"
    public static let web = "mobile_web"
    public static let qrcode = "qrcode"
}

/// Transaction modes sent as `transaction_mode`.
public enum TransactionMode {
    public static let oneOff = "oneoff"
    public static let recurring = "recurring"
}

/// Payment method names used by the API.
public enum PaymentMethodKeys {
    public static let card = "card"
    public static let applePay = "applepay"
    public static let wechatPay = "wechatpay"
}

/// Billing fields the card form collects.
public struct RequiredBillingContactFields: OptionSet {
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
