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
    var applePayResult: AirwallexPaymentResult = .success(paymentConsentId: nil)

    var confirmCardPaymentCalled = false
    var confirmCardPaymentCard: AWXCard?
    var confirmCardPaymentBilling: AWXPlaceDetails?
    var confirmCardPaymentSaveCard: Bool?
    var cardPaymentResult: AirwallexPaymentResult = .success(paymentConsentId: nil)

    var confirmConsentPaymentCalled = false
    var confirmConsentPaymentConsent: AWXPaymentConsent?
    var consentPaymentResult: AirwallexPaymentResult = .success(paymentConsentId: nil)

    var confirmRedirectPaymentCalled = false
    var confirmRedirectPaymentMethod: AWXPaymentMethod?
    var redirectPaymentResult: AirwallexPaymentResult = .success(paymentConsentId: nil)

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
    func startPayment() async -> AirwallexPaymentResult {
        confirmApplePayCalled = true
        return applePayResult
    }

    func confirmIntentWithCard(_ card: AWXCard, billing: AWXPlaceDetails?, saveCard: Bool) async -> AirwallexPaymentResult {
        confirmCardPaymentCalled = true
        confirmCardPaymentCard = card
        confirmCardPaymentBilling = billing
        confirmCardPaymentSaveCard = saveCard
        return cardPaymentResult
    }

    func confirmIntentWithConsent(_ consent: AWXPaymentConsent) async -> AirwallexPaymentResult {
        confirmConsentPaymentCalled = true
        confirmConsentPaymentConsent = consent
        return consentPaymentResult
    }

    func confirmIntentWithConsent(_ consentId: String, requiresCVC _: Bool) async -> AirwallexPaymentResult {
        confirmConsentPaymentCalled = true
        let consent = AWXPaymentConsent()
        consent.id = consentId
        confirmConsentPaymentConsent = consent
        return consentPaymentResult
    }

    func confirmPaymentIntent(with name: String, additionalInfo _: [String: String]?) async -> AirwallexPaymentResult {
        confirmRedirectPaymentCalled = true
        let paymentMethod = AWXPaymentMethod()
        paymentMethod.type = name
        confirmRedirectPaymentMethod = paymentMethod
        return redirectPaymentResult
    }

    func confirmPaymentIntent(with paymentMethod: AWXPaymentMethod) async -> AirwallexPaymentResult {
        confirmRedirectPaymentCalled = true
        confirmRedirectPaymentMethod = paymentMethod
        return redirectPaymentResult
    }
}
