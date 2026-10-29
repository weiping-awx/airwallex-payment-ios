//
//  ConfirmPaymentRequest.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import Foundation

/// Confirms a Payment Intent (`POST /api/v1/pa/payment_intents/{id}/confirm`)
/// or a Checkout Session (`POST /api/v1/payer/checkout_sessions/confirm`).
public final class ConfirmPaymentRequest: AWXRequest, APIRequestDescribing {
    private var isCheckoutSession: Bool {
        (paymentIntentId ?? "").isEmpty
    }

    package var credential: APICredential {
        isCheckoutSession ? .checkoutToken : .clientSecret
    }

    package var baseURL: APIBaseURL {
        isCheckoutSession ? .checkout : .payment
    }

    /// Payment Intent unique identifier. Nil for Checkout Session confirmation.
    public var paymentIntentId: String?

    /// Customer who intends to pay for the Payment Intent.
    public var customerId: String?

    /// The Payment Method to use for the Payment Intent.
    public var paymentMethod: PaymentMethod?

    /// The Payment Consent referenced for this recurring payment.
    public var paymentConsent: PaymentConsent?

    /// Options for Payment Method.
    public var options: PaymentMethodOptions?

    /// Client device information. It is recommended to provide this data to increase the odds of having frictionless 3DS.
    public var device: Device?

    /// The web page URL or application scheme URI to redirect the customer after payment authentication or cancellation.
    public var returnURL: String?

    /// The associated Payment Consent to set up along with the Payment Intent.
    public var consentOptions: PaymentConsentOptions?

    public override func path() -> String {
        if let paymentIntentId, !paymentIntentId.isEmpty {
            return "/api/v1/pa/payment_intents/\(paymentIntentId)/confirm"
        }
        return "/api/v1/payer/checkout_sessions/confirm"
    }

    public override func method() -> AWXHTTPMethod {
        AWXHTTPMethodPOST
    }

    public override func responseClass() -> AnyClass? {
        isCheckoutSession ? nil : AWXConfirmPaymentIntentResponse.self
    }

    public override func postData() -> Data? {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = isCheckoutSession ? .convertToCamelCase : .convertToSnakeCase
        do {
            return try encoder.encode(self)
        } catch {
            AnalyticsLogger.shared.logError(error, withEventName: "encoding_failed")
            SDKLogger.error(error.localizedDescription)
            return nil
        }
    }
}

extension ConfirmPaymentRequest: Encodable {
    private enum CodingKeys: String, CodingKey {
        case requestId
        case customerId
        case paymentConsentId
        case paymentMethod
        case paymentMethodOptions
        case returnUrl
        case deviceData
        case integrationData
        case paymentConsent
    }

    private struct IntegrationData: Encodable {
        let type = "mobile_sdk"
        let version = "ios-release-\(AWXSDKVersion())"
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(requestId, forKey: .requestId)
        if let customerId, !customerId.isEmpty {
            try container.encode(customerId, forKey: .customerId)
        }
        if let consentId = paymentConsent?.id, !consentId.isEmpty {
            try container.encode(consentId, forKey: .paymentConsentId)
        }
        try container.encodeIfPresent(paymentMethod, forKey: .paymentMethod)
        try container.encodeIfPresent(options, forKey: .paymentMethodOptions)
        try container.encodeIfPresent(returnURL, forKey: .returnUrl)
        try container.encodeIfPresent(device, forKey: .deviceData)
        try container.encode(IntegrationData(), forKey: .integrationData)
        try container.encodeIfPresent(consentOptions, forKey: .paymentConsent)
    }
}
