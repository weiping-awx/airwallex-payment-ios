//
//  RequestCheckoutResponse+Models.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import Foundation

extension RequestCheckoutResponse {
    /// Consent options for `SUBSCRIPTION` and `SETUP`. A `PAYMENT` checkout has none.
    package var paymentConsentOptions: PaymentConsentOptions? {
        switch mode {
        case .subscription, .setup:
            let nextTriggeredBy = configuration.paymentOptions?.paymentMethodSave?.nextTriggeredBy ?? .customer
            return PaymentConsentOptions(nextTriggeredBy: nextTriggeredBy)
        case .payment:
            return nil
        }
    }

    /// Billing details from the checkout customer. Nil when the customer has no contact data.
    package var billingDetails: AWXPlaceDetails? {
        customer?.placeDetails
    }
}

extension RequestCheckoutResponse: PaymentResultResponse {
    package var nextAction: AWXConfirmPaymentNextAction? {
        (paymentIntent?.nextAction ?? paymentConsent?.nextAction)?.confirmPaymentNextAction
    }

    package var consentId: String? {
        let candidates = [paymentConsentId, paymentConsent?.id]
        return candidates.compactMap { $0 }.first { !$0.isEmpty }
    }
}
