//
//  GetAvailableBanksRequest.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// `GET /api/v1/pa/config/banks` or `GET /api/v1/payer/checkout_sessions/banks`.
public final class GetAvailableBanksRequest: APIRequest {
    /// Selects the checkout-session path, bearer token, and camelCase query names.
    package let isCheckoutSession: Bool
    /// Payment method type whose banks should be listed.
    public let paymentMethodType: String
    /// Shopper country code.
    public let countryCode: String?
    /// Language for display names.
    public let lang: String?

    public convenience init(
        paymentMethodType: String,
        countryCode: String? = nil,
        lang: String? = nil
    ) {
        self.init(
            paymentMethodType: paymentMethodType,
            isCheckoutSession: false,
            countryCode: countryCode,
            lang: lang
        )
    }

    package init(
        paymentMethodType: String,
        isCheckoutSession: Bool,
        countryCode: String? = nil,
        lang: String? = nil
    ) {
        self.paymentMethodType = paymentMethodType
        self.isCheckoutSession = isCheckoutSession
        self.countryCode = countryCode
        self.lang = lang
        super.init()
    }

    package override var credential: APICredential {
        isCheckoutSession ? .checkoutToken : .clientSecret
    }

    package override var baseURL: APIBaseURL {
        isCheckoutSession ? .checkout : .payment
    }

    package override var path: String {
        if isCheckoutSession {
            return "/api/v1/payer/checkout_sessions/banks"
        } else {
            return "/api/v1/pa/config/banks"
        }
    }

    package override var keyDecodingStrategy: JSONDecoder.KeyDecodingStrategy { .convertFromSnakeCase }

    package override var payload: (any Encodable)? {
        if isCheckoutSession {
            CheckoutQuery(
                paymentMethodType: paymentMethodType,
                countryCode: countryCode,
                lang: lang
            )
        } else {
            PaymentQuery(
                paymentMethodType: paymentMethodType,
                countryCode: countryCode,
                lang: lang
            )
        }
    }

    private struct PaymentQuery: Encodable {
        let paymentMethodType: String
        let allLogos = true
        let countryCode: String?
        let lang: String?

        private enum CodingKeys: String, CodingKey {
            case paymentMethodType = "payment_method_type"
            case allLogos = "__all_logos"
            case countryCode = "country_code"
            case lang
        }
    }

    private struct CheckoutQuery: Encodable {
        let paymentMethodType: String
        let allLogos = true
        let countryCode: String?
        let lang: String?

        private enum CodingKeys: String, CodingKey {
            case paymentMethodType
            case allLogos = "__all_logos"
            case countryCode
            case lang
        }
    }
}
