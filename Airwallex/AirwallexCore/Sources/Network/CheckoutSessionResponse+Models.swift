//
//  CheckoutSessionResponse+Models.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

extension CheckoutSessionResponse {
    /// Consent options for `SUBSCRIPTION`, `SETUP`, and a `PAYMENT` checkout that saves the method.
    package var paymentConsentOptions: PaymentConsentOptions? {
        guard customerId != nil else {
            // if no customerId, it is a one-off guest checkout
            return nil
        }
        let nextTriggeredBy = configuration.paymentOptions?.paymentMethodSave?.nextTriggeredBy ?? .customer
        switch mode {
        case .subscription, .setup:
            return PaymentConsentOptions(nextTriggeredBy: nextTriggeredBy)
        case .payment:
            if configuration.paymentOptions?.paymentMethodSave?.mode == .enabled {
                return PaymentConsentOptions(nextTriggeredBy: nextTriggeredBy)
            } else {
                return nil
            }
        case .unknown:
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

    /// First non-empty customer id from the payer payload.
    var customerIdentifier: String? {
        let candidates = [
            customerId,
            paymentModeDetails?.paymentCustomerId,
            subscriptionModeDetails?.billingCustomerExternalId
        ]
        return candidates.compactMap { $0 }.first { !$0.isEmpty }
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
    public var supportedCardSchemes: [CardBrand] {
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
