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
    package enum Target: Equatable, Sendable {
        case paymentIntent(id: String)
        case checkoutSession
    }

    /// Immutable routing decision. Never inferred from payload fields.
    package let target: Target

    /// Payment Intent unique identifier. Nil for Checkout Session confirmation.
    public var paymentIntentId: String? {
        if case .paymentIntent(let id) = target { return id }
        return nil
    }

    /// Unique identifier for the confirmation request.
    public let requestId: String

    /// Customer who intends to pay for the Payment Intent.
    public let customerId: String?

    /// Unique identifier of the Payment Consent referenced for this payment.
    public let paymentConsentId: String?

    /// The Payment Method to use for the Payment Intent.
    public let paymentMethod: PaymentMethod?

    /// Options for Payment Method.
    public let paymentMethodOptions: PaymentMethodOptions?

    /// The web page URL or application scheme URI to redirect the customer after payment authentication or cancellation.
    public let returnUrl: String?

    /// Client device information. It is recommended to provide this data to increase the odds of having frictionless 3DS.
    public let deviceData: Device?

    /// The associated Payment Consent to set up along with the Payment Intent.
    public let paymentConsent: PaymentConsentOptions?

    private let integrationData = IntegrationData()

    public convenience init(
        paymentIntentId: String,
        requestId: String = UUID().uuidString,
        customerId: String? = nil,
        paymentConsentId: String? = nil,
        paymentMethod: PaymentMethod? = nil,
        paymentMethodOptions: PaymentMethodOptions? = nil,
        returnUrl: String? = nil,
        deviceData: Device? = nil,
        paymentConsent: PaymentConsentOptions? = nil
    ) {
        self.init(
            target: .paymentIntent(id: paymentIntentId),
            requestId: requestId,
            customerId: customerId,
            paymentConsentId: paymentConsentId,
            paymentMethod: paymentMethod,
            paymentMethodOptions: paymentMethodOptions,
            returnUrl: returnUrl,
            deviceData: deviceData,
            paymentConsent: paymentConsent
        )
    }

    package init(
        target: Target,
        requestId: String = UUID().uuidString,
        customerId: String? = nil,
        paymentConsentId: String? = nil,
        paymentMethod: PaymentMethod? = nil,
        paymentMethodOptions: PaymentMethodOptions? = nil,
        returnUrl: String? = nil,
        deviceData: Device? = nil,
        paymentConsent: PaymentConsentOptions? = nil
    ) {
        self.target = target
        self.requestId = requestId
        self.customerId = customerId
        self.paymentConsentId = paymentConsentId
        self.paymentMethod = paymentMethod
        self.paymentMethodOptions = paymentMethodOptions
        self.returnUrl = returnUrl
        self.deviceData = deviceData
        self.paymentConsent = paymentConsent
        super.init()
    }

    private var isCheckoutSession: Bool {
        target == .checkoutSession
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

    package override var path: String {
        switch target {
        case .paymentIntent(let id):
            return "/api/v1/pa/payment_intents/\(id)/confirm"
        case .checkoutSession:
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
