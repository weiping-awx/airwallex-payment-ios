//
//  CheckoutSessionResponse+Models.swift
//  AirwallexCoreSwift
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
    package func validateSupportedCheckout() throws {
        let supported = type == .payment && (mode == .payment || mode == .setup)
        guard supported else {
            throw Session.ValidationError.invalidCheckoutSession(
                "Checkout type \(type.rawValue) and mode \(mode.rawValue) is not currently supported by this SDK"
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

    /// Card scheme names the checkout form should offer.
    ///
    /// Prefers merchant `supportedCardNetworks`. Falls back to the `card` method's schemes.
    /// Appends Maestro when Mastercard is present and Maestro is absent.
    public var supportedCardSchemeNames: [String] {
        let names: [String]
        if let merchantNetworks = configuration.paymentOptions?.supportedCardNetworks, !merchantNetworks.isEmpty {
            names = merchantNetworks
        } else if let cardSchemes = availablePaymentMethods?
            .first(where: { $0.name.caseInsensitiveCompare(PaymentMethodKeys.card) == .orderedSame })?
            .cardSchemes,
                  !cardSchemes.isEmpty {
            names = cardSchemes
        } else {
            return []
        }
        return Self.includingMaestroIfNeeded(names)
    }

    private static func includingMaestroIfNeeded(_ names: [String]) -> [String] {
        let containsMastercard = names.contains {
            $0.caseInsensitiveCompare("mastercard") == .orderedSame
        }
        let containsMaestro = names.contains {
            $0.caseInsensitiveCompare("maestro") == .orderedSame
        }
        guard containsMastercard && !containsMaestro else { return names }
        return names + ["maestro"]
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
