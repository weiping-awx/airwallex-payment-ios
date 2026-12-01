//
//  CheckoutSessionResponse+Models.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

extension CheckoutSessionResponse {
    /// Party configured to trigger subsequent payments, if specified.
    package var nextTriggeredBy: NextTriggerBy? {
        configuration.paymentOptions?.paymentMethodSave?.nextTriggeredBy
    }

    /// Consent options for `SETUP` and a `PAYMENT` checkout with `paymentMethodSave.mode == ENABLED`.
    package var paymentConsentOptions: PaymentConsentOptions? {
        guard customerId != nil else {
            // if no customerId, it is a one-off guest checkout
            return nil
        }
        switch mode {
        case .setup:
            return PaymentConsentOptions(
                nextTriggeredBy: nextTriggeredBy ?? .merchant,
                isOmittable: true
            )
        case .payment:
            if configuration.paymentOptions?.paymentMethodSave?.mode == .enabled {
                return PaymentConsentOptions(
                    nextTriggeredBy: nextTriggeredBy ?? .customer,
                    isOmittable: true
                )
            } else {
                return nil
            }
        case .subscription, .unknown:
            return nil
        }
    }

    /// Accepts `type` `PAYMENT` with `mode` `PAYMENT` or `SETUP`.
    package func validateSupportedCheckout() throws(AirwallexError) {
        let supported = type == .payment && (mode == .payment || mode == .setup)
        guard supported else {
            throw AirwallexError(
                code: .invalidCheckoutSession,
                message: "Checkout type \(type.rawValue) and mode \(mode.rawValue) is not currently supported by this SDK"
            )
        }
    }

    /// Non-empty customer id from the payer payload.
    var customerIdentifier: String? {
        guard let customerId, !customerId.isEmpty else { return nil }
        return customerId
    }

    var preferredLocale: String? {
        let trimmed = locale?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let trimmed, !trimmed.isEmpty else { return nil }
        return trimmed
    }

    var shopperCountryCode: String? {
        if let code = Self.isoCountryCode(customer?.address?.countryCode) {
            return code
        }
        if let code = Self.isoCountryCode(ipCountryCode) {
            return code
        }
        return nil
    }

    /// Card schemes the checkout form should offer.
    ///
    /// Prefers merchant `supportedCardNetworks`. Falls back to the `card` method's schemes.
    package var supportedCardSchemes: [CardBrand] {
        if let merchantNetworks = configuration.paymentOptions?.supportedCardNetworks, !merchantNetworks.isEmpty {
            return merchantNetworks
        }
        if let cardSchemes = availablePaymentMethods?
            .first(where: { $0.name.caseInsensitiveCompare(PaymentMethodKeys.card) == .orderedSame })?
            .cardSchemes,
           !cardSchemes.isEmpty {
            return cardSchemes
        }
        return []
    }

    private static func isoCountryCode(_ code: String?) -> String? {
        guard let code else { return nil }
        let normalized = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard NSLocale.isoCountryCodes.contains(normalized) else { return nil }
        return normalized
    }
}

extension CheckoutSessionResponse: PaymentResultResponse {
    package var nextAction: NextAction? {
        paymentIntent?.nextAction ?? paymentConsent?.nextAction
    }

    package var consentId: String? {
        let candidates = [
            paymentConsentId,
            paymentConsent?.id,
            paymentIntent?.latestPaymentAttempt?.paymentConsentId
        ]
        return candidates.compactMap { $0 }.first { !$0.isEmpty }
    }
}
