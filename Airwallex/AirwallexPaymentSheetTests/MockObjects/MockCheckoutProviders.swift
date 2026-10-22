//
//  MockCheckoutProviders.swift
//  AirwallexPaymentSheetTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
#if canImport(AirwallexCoreSwift)
import AirwallexCoreSwift
#endif
@testable import AirwallexPayment

/// Records checkout calls made through `PaymentContext.confirm*` by standing in as every provider.
class MockCheckoutProviders: ProviderFactoryProtocol, ApplePayProviderProtocol, CardProviderProtocol, RedirectProviderProtocol {

    var confirmApplePayCalled = false
    var applePayResult: PaymentResult = .success(consentId: nil)

    var confirmCardPaymentCalled = false
    var confirmCardPaymentCard: AWXCard?
    var confirmCardPaymentBilling: AWXPlaceDetails?
    var confirmCardPaymentSaveCard: Bool?
    var cardPaymentResult: PaymentResult = .success(consentId: nil)

    var confirmConsentPaymentCalled = false
    var confirmConsentPaymentConsent: AWXPaymentConsent?
    var consentPaymentResult: PaymentResult = .success(consentId: nil)

    var confirmRedirectPaymentCalled = false
    var confirmRedirectPaymentMethod: AWXPaymentMethod?
    var redirectPaymentResult: PaymentResult = .success(consentId: nil)

    @MainActor
    func applePayProvider(context _: PaymentContext) -> ApplePayProviderProtocol {
        self
    }

    func cardProvider(context _: PaymentContext) -> CardProviderProtocol {
        self
    }

    func redirectProvider(context _: PaymentContext) -> RedirectProviderProtocol {
        self
    }

    @MainActor
    func startPayment() async -> PaymentResult {
        confirmApplePayCalled = true
        return applePayResult
    }

    func confirmIntentWithCard(_ card: AWXCard, billing: AWXPlaceDetails?, saveCard: Bool) async -> PaymentResult {
        confirmCardPaymentCalled = true
        confirmCardPaymentCard = card
        confirmCardPaymentBilling = billing
        confirmCardPaymentSaveCard = saveCard
        return cardPaymentResult
    }

    func confirmIntentWithConsent(_ consent: AWXPaymentConsent) async -> PaymentResult {
        confirmConsentPaymentCalled = true
        confirmConsentPaymentConsent = consent
        return consentPaymentResult
    }

    func confirmIntentWithConsent(_ consentId: String, requiresCVC _: Bool) async -> PaymentResult {
        confirmConsentPaymentCalled = true
        let consent = AWXPaymentConsent()
        consent.id = consentId
        confirmConsentPaymentConsent = consent
        return consentPaymentResult
    }

    func confirmPaymentIntent(with name: String, additionalInfo _: [String: String]?) async -> PaymentResult {
        confirmRedirectPaymentCalled = true
        let paymentMethod = AWXPaymentMethod()
        paymentMethod.type = name
        confirmRedirectPaymentMethod = paymentMethod
        return redirectPaymentResult
    }

    func confirmPaymentIntent(with paymentMethod: AWXPaymentMethod) async -> PaymentResult {
        confirmRedirectPaymentCalled = true
        confirmRedirectPaymentMethod = paymentMethod
        return redirectPaymentResult
    }
}
