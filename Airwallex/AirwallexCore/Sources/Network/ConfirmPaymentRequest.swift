//
//  ConfirmPaymentRequest.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// Confirms a Payment Intent (`POST /api/v1/pa/payment_intents/{id}/confirm`)
/// or a Checkout Session (`POST /api/v1/payer/checkout_sessions/confirm`).
public final class ConfirmPaymentRequest: APIRequest, Encodable, IdentifiableRequest {
    private var isCheckoutSession: Bool {
        (paymentIntentId ?? "").isEmpty
    }

    package override var credential: APICredential {
        isCheckoutSession ? .checkoutToken : .clientSecret
    }

    package override var baseURL: APIBaseURL {
        isCheckoutSession ? .checkout : .payment
    }

    package override var keyEncodingStrategy: JSONEncoder.KeyEncodingStrategy {
        isCheckoutSession ? .convertToCamelCase : .convertToSnakeCase
    }

    package override var keyDecodingStrategy: JSONDecoder.KeyDecodingStrategy {
        isCheckoutSession ? .useDefaultKeys : .convertFromSnakeCase
    }

    package override var payload: (any Encodable)? { self }

    /// Payment Intent unique identifier. Nil for Checkout Session confirmation.
    public var paymentIntentId: String?

    /// Unique identifier for the confirmation request.
    public var requestId = UUID().uuidString

    /// Customer who intends to pay for the Payment Intent.
    public var customerId: String?

    /// Unique identifier of the Payment Consent referenced for this payment.
    public var paymentConsentId: String?

    /// The Payment Method to use for the Payment Intent.
    public var paymentMethod: PaymentMethod?

    /// Options for Payment Method.
    public var paymentMethodOptions: PaymentMethodOptions?

    /// The web page URL or application scheme URI to redirect the customer after payment authentication or cancellation.
    public var returnUrl: String?

    /// Client device information. It is recommended to provide this data to increase the odds of having frictionless 3DS.
    public var deviceData: Device?

    /// The associated Payment Consent to set up along with the Payment Intent.
    public var paymentConsent: PaymentConsentOptions?

    private let integrationData = IntegrationData()

    package override var path: String {
        if let paymentIntentId, !paymentIntentId.isEmpty {
            return "/api/v1/pa/payment_intents/\(paymentIntentId)/confirm"
        } else {
            return "/api/v1/payer/checkout_sessions/confirm"
        }
    }

    package override var method: HTTPMethod { .post }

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

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(requestId, forKey: .requestId)
        try container.encodeIfPresent(customerId, forKey: .customerId)
        try container.encodeIfPresent(paymentConsentId, forKey: .paymentConsentId)
        try container.encodeIfPresent(paymentMethod, forKey: .paymentMethod)
        try container.encodeIfPresent(paymentMethodOptions, forKey: .paymentMethodOptions)
        try container.encodeIfPresent(returnUrl, forKey: .returnUrl)
        try container.encodeIfPresent(deviceData, forKey: .deviceData)
        try container.encode(integrationData, forKey: .integrationData)
        if let paymentConsent, !paymentConsent.isOmittable {
            try container.encode(paymentConsent, forKey: .paymentConsent)
        }
    }

    private struct IntegrationData: Encodable {
        let type = "mobile_sdk"
        let version = "ios-release-\(SDKVersion.current)"
    }
}
