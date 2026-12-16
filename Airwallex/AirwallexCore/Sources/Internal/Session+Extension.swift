//
//  Session+Extension.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

package extension Session {
    /// Validates that the session has coherent country, currency, amount, customer, and credential settings.
    func validate() throws(AirwallexError) {
        guard NSLocale.isoCountryCodes.contains(countryCode) else {
            throw AirwallexError(
                code: .invalidSession,
                message: "invalid country code: \(String(describing: countryCode))"
            )
        }

        guard NSLocale.isoCurrencyCodes.contains(currency) else {
            throw AirwallexError(
                code: .invalidSession,
                message: "Invalid currency code: \(String(describing: currency)), ISO 4217 currency code required"
            )
        }

        guard paymentIntent != nil || paymentIntentProvider != nil || isCheckoutSession else {
            throw AirwallexError(
                code: .invalidPaymentIntent,
                message: "Payment intent, intent provider, or checkout token should exist"
            )
        }
        if let paymentIntent {
            try validate(paymentIntent: paymentIntent)
            if let options = paymentConsentOptions {
                guard let customerId = customerId, !customerId.isEmpty else {
                    throw AirwallexError(
                        code: .invalidCustomerId,
                        message: "Customer ID required"
                    )
                }
                try options.validate()
                if let currency = options.termsOfUse?.paymentCurrency {
                    guard paymentIntent.currency == currency else {
                        throw AirwallexError(
                            code: .invalidSession,
                            message: "There is a currency mismatch between the payment intent and the terms of use"
                        )
                    }
                }
            } else {
                guard let amount = paymentIntent.amount, amount > 0 else {
                    throw AirwallexError(
                        code: .invalidAmount,
                        message: "Amount should greater than 0 for one-off payment"
                    )
                }
            }
        }
        if let customerId = customerId {
            guard !customerId.isEmpty else {
                throw AirwallexError(
                    code: .invalidCustomerId,
                    message: "Customer ID should never be empty string"
                )
            }
        }
    }

    private func validate(paymentIntent: PaymentIntent) throws(AirwallexError) {
        guard !paymentIntent.id.isEmpty else {
            throw AirwallexError(
                code: .invalidPaymentIntent,
                message: "Intent id required"
            )
        }

        guard let clientSecret = paymentIntent.clientSecret, !clientSecret.isEmpty else {
            throw AirwallexError(
                code: .invalidPaymentIntent,
                message: "Client secret required"
            )
        }
    }

    /// Card-saving policy derived from the session configuration and checkout response.
    enum CardSavePolicy: Equatable, Sendable {
        /// Card saving is not offered or enabled.
        case disabled
        /// Show a save-card opt-in; save only when the shopper chooses to.
        case collectConsent(nextTriggeredBy: NextTriggerBy)
        /// Card is saved automatically without a checkbox.
        case automatic(nextTriggeredBy: NextTriggerBy)
    }

    /// Card-saving policy for this session.
    var cardSavePolicy: CardSavePolicy {
        guard let customerId, !customerId.isEmpty else {
            return .disabled
        }
        if isCheckoutSession {
            guard let checkoutSession else {
                return .disabled
            }
            switch checkoutSession.mode {
            case .setup:
                return .automatic(nextTriggeredBy: checkoutSession.nextTriggeredBy ?? .merchant)
            case .payment:
                let trigger = checkoutSession.nextTriggeredBy ?? .customer
                switch checkoutSession.configuration.paymentOptions?.paymentMethodSave?.mode ?? .collectConsent {
                case .enabled:
                    return .automatic(nextTriggeredBy: trigger)
                case .collectConsent:
                    return .collectConsent(nextTriggeredBy: trigger)
                case .disabled, .unknown:
                    return .disabled
                }
            case .subscription, .unknown:
                return .disabled
            }
        }
        if let paymentConsentOptions {
            return .automatic(nextTriggeredBy: paymentConsentOptions.nextTriggeredBy)
        }
        return .collectConsent(nextTriggeredBy: .customer)
    }

    /// Resolves normalized supported card schemes for this session.
    ///
    /// Checkout sessions use the checkout payload's schemes (ignoring `fallback`);
    /// intent sessions normalize `fallback` (from `PaymentMethodTypeConfig.cardSchemes`).
    func resolvedCardSchemes(fallback: [CardBrand]?) -> [CardBrand] {
        if isCheckoutSession {
            return checkoutSession?.supportedCardSchemes ?? []
        }
        return (fallback ?? []).normalizedSupportedCardSchemes
    }

    /// Checkout session identifier decoded from `checkoutToken`'s `resource_id` claim.
    var checkoutSessionId: String? {
        JWTDecoder.checkoutSessionId(from: checkoutToken)
    }

    /// Merchant name displayed to the shopper in MIT consent copy.
    var businessName: String {
        if isCheckoutSession {
            if let name = Self.trimmedNonEmpty(checkoutSession?.paymentIntentData?.descriptor) {
                return name
            }
            if let name = Self.trimmedNonEmpty(checkoutSession?.legalEntity?.name) {
                return name
            }
        } else if let name = Self.trimmedNonEmpty(paymentIntent?.descriptor) {
            return name
        }
        return Self.trimmedNonEmpty(JWTDecoder.businessName(from: clientSecret)) ?? ""
    }

    private static func trimmedNonEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }
}
