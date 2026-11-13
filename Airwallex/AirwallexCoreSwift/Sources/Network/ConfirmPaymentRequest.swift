//
//  ConfirmPaymentRequest.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// Confirms a Payment Intent (`POST /api/v1/pa/payment_intents/{id}/confirm`)
/// or a Checkout Session (`POST /api/v1/payer/checkout_sessions/confirm`).
public final class ConfirmPaymentRequest: APIRequest {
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

    package override var payload: (any Encodable)? {
        Body(
            requestId: requestId,
            customerId: customerId,
            paymentConsentId: paymentConsent?.id,
            paymentMethod: paymentMethod,
            paymentMethodOptions: options,
            returnUrl: returnURL,
            deviceData: device,
            paymentConsent: consentOptions
        )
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

    package override var path: String {
        if let paymentIntentId, !paymentIntentId.isEmpty {
            return "/api/v1/pa/payment_intents/\(paymentIntentId)/confirm"
        }
        return "/api/v1/payer/checkout_sessions/confirm"
    }

    package override var method: HTTPMethod { .post }

    private struct Body: Encodable {
        let requestId: String
        let customerId: String?
        let paymentConsentId: String?
        let paymentMethod: PaymentMethod?
        let paymentMethodOptions: PaymentMethodOptions?
        let returnUrl: String?
        let deviceData: Device?
        let integrationData = IntegrationData()
        let paymentConsent: PaymentConsentOptions?

        struct IntegrationData: Encodable {
            let type = "mobile_sdk"
            let version = "ios-release-\(SDKVersion.current)"
        }
    }
}
