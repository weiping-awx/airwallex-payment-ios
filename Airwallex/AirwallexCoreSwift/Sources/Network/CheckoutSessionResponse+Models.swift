//
//  CheckoutSessionResponse+Models.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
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

    /// Billing details from the checkout customer. Nil when the customer has no contact data.
    package var billingDetails: AWXPlaceDetails? {
        customer?.placeDetails
    }
}

extension CheckoutSessionResponse: PaymentResultResponse {
    package var nextAction: AWXConfirmPaymentNextAction? {
        (paymentIntent?.nextAction ?? paymentConsent?.nextAction)?.confirmPaymentNextAction
    }

    package var consentId: String? {
        let candidates = [paymentConsentId, paymentConsent?.id]
        return candidates.compactMap { $0 }.first { !$0.isEmpty }
    }
}
