//
//  MockPaymentSessionHandler.swift
//  AirwallexPaymentSheetTests
//
//  Created by Weiping Li on 2025/2/27.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
@testable import AirwallexPaymentSheet

/// Mock implementation of PaymentSessionHandlerProtocol for testing.
@MainActor
class MockPaymentSessionHandler: PaymentSessionHandlerProtocol {

    // MARK: - Protocol Properties

    var showIndicator: Bool = true

    // MARK: - Call Tracking

    var confirmCardPaymentCalled = false
    var confirmCardPaymentCard: AWXCard?
    var confirmCardPaymentBilling: AWXPlaceDetails?
    var confirmCardPaymentSaveCard: Bool?

    var confirmConsentPaymentCalled = false
    var confirmConsentPaymentConsent: AWXPaymentConsent?

    var cardPaymentResult: AirwallexPaymentResult = .success(paymentConsentId: nil)
    var consentPaymentResult: AirwallexPaymentResult = .success(paymentConsentId: nil)

    var confirmApplePayCalled = false

    var confirmRedirectPaymentCalled = false
    var confirmRedirectPaymentMethod: AWXPaymentMethod?
    var redirectPaymentResult: AirwallexPaymentResult = .success(paymentConsentId: nil)

    // MARK: - Protocol Methods

    func confirmCardPayment(with card: AWXCard, billing: AWXPlaceDetails?, saveCard: Bool) async -> AirwallexPaymentResult {
        confirmCardPaymentCalled = true
        confirmCardPaymentCard = card
        confirmCardPaymentBilling = billing
        confirmCardPaymentSaveCard = saveCard
        return cardPaymentResult
    }

    func confirmConsentPayment(with consent: AWXPaymentConsent) async -> AirwallexPaymentResult {
        confirmConsentPaymentCalled = true
        confirmConsentPaymentConsent = consent
        return consentPaymentResult
    }

    func confirmApplePay() async -> AirwallexPaymentResult {
        confirmApplePayCalled = true
        return .success(paymentConsentId: nil)
    }

    func confirmRedirectPayment(with paymentMethod: AWXPaymentMethod) async -> AirwallexPaymentResult {
        confirmRedirectPaymentCalled = true
        confirmRedirectPaymentMethod = paymentMethod
        return redirectPaymentResult
    }

    // MARK: - Reset

    func reset() {
        showIndicator = true
        confirmCardPaymentCalled = false
        confirmCardPaymentCard = nil
        confirmCardPaymentBilling = nil
        confirmCardPaymentSaveCard = nil
        confirmConsentPaymentCalled = false
        confirmConsentPaymentConsent = nil
        cardPaymentResult = .success(paymentConsentId: nil)
        consentPaymentResult = .success(paymentConsentId: nil)
        confirmApplePayCalled = false
        confirmRedirectPaymentCalled = false
        confirmRedirectPaymentMethod = nil
        redirectPaymentResult = .success(paymentConsentId: nil)
    }
}

/// Mock factory that returns a MockPaymentSessionHandler for testing.
@MainActor
class MockPaymentSessionHandlerFactory: PaymentSessionHandlerFactory {

    var mockHandler: MockPaymentSessionHandler
    var createHandlerCalled = false
    var lastSession: Session?
    var lastMethodType: AWXPaymentMethodType?

    init(mockHandler: MockPaymentSessionHandler? = nil) {
        self.mockHandler = mockHandler ?? MockPaymentSessionHandler()
    }

    func createHandler(
        session: Session,
        methodType: AWXPaymentMethodType?,
        paymentUIContext: any PaymentUIContextProviding
    ) -> PaymentSessionHandlerProtocol {
        createHandlerCalled = true
        lastSession = session
        lastMethodType = methodType
        return mockHandler
    }

    func reset() {
        createHandlerCalled = false
        lastSession = nil
        lastMethodType = nil
        mockHandler.reset()
    }
}
