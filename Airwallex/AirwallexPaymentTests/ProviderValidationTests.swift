//
//  ProviderValidationTests.swift
//  PaymentTests
//
//  Created by Weiping Li on 2025/3/26.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
import UIKit
import XCTest

class ProviderValidationTests: XCTestCase {

    private var mockPaymentResultDelegate: MockPaymentResultDelegate!
    private var mockSession: Session!
    private var mockCustomerId = "customer_id"
    private var mockClientSecret = "client_secret"
    private var mockIntentId = "intent_id"
    private var mockPaymentIntent: PaymentIntent!
    private var mockApplePayOptions: ApplePayOptions!

    private var mockMethodType: PaymentMethodTypeConfig!
    private var mockValidCard: Card!

    override func setUpWithError() throws {
        try super.setUpWithError()
        mockPaymentResultDelegate = MockPaymentResultDelegate()
        mockMethodType = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            cardSchemes: CardBrand.allAvailable,
            resources: .init()
        )

        mockPaymentIntent = PaymentIntent(
            id: mockIntentId,
            status: .requiresPaymentMethod,
            amount: Decimal(string: "99"),
            currency: "AUD",
            customerId: "mock_customer_id",
            clientSecret: mockClientSecret
        )

        mockApplePayOptions = ApplePayOptions(merchantIdentifier: "merchant_id")

        mockSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            applePayOptions: mockApplePayOptions
        )

        mockValidCard = Card(
            number: "4111111111111111",
            expiryMonth: "12",
            expiryYear: "2030",
            cvc: "123",
            name: "John Doe"
        )
    }

    func testApplePayProviderInvalidMethodType() {
        mockMethodType = mockMethodType.with(name: PaymentMethodKeys.card)
        XCTAssertThrowsError(try ApplePayProvider.validate(paymentMethodType: mockMethodType, session: mockSession)) { error in
            XCTAssertEqual((error as? AirwallexError)?.code, .invalidPaymentMethod)
        }
    }

    func testApplePayProviderInvalidApplePayOptions() {
        mockMethodType = mockMethodType.with(name: PaymentMethodKeys.applePay)
        XCTAssertNoThrow(try ApplePayProvider.validate(paymentMethodType: mockMethodType, session: mockSession))

        let sessionWithoutOptions = Session(paymentIntent: mockPaymentIntent, countryCode: "AU")
        XCTAssertThrowsError(try ApplePayProvider.validate(paymentMethodType: mockMethodType, session: sessionWithoutOptions)) { error in
            XCTAssertEqual((error as? AirwallexError)?.code, .invalidApplePayConfiguration)
        }

        let invalidMerchantSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            applePayOptions: ApplePayOptions(merchantIdentifier: "")
        )
        XCTAssertThrowsError(try ApplePayProvider.validate(paymentMethodType: mockMethodType, session: invalidMerchantSession)) { error in
            XCTAssertEqual((error as? AirwallexError)?.code, .invalidApplePayConfiguration)
        }

        mockApplePayOptions.supportedNetworks = [.cartesBancaires]
        mockSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            applePayOptions: mockApplePayOptions
        )
        XCTAssertThrowsError(try ApplePayProvider.validate(paymentMethodType: mockMethodType, session: mockSession)) { error in
            XCTAssertEqual((error as? AirwallexError)?.code, .invalidApplePayConfiguration)
        }
    }

    func testCardProviderValidateWithCard() {
        mockMethodType = mockMethodType.with(name: PaymentMethodKeys.card)
        XCTAssertNoThrow(try CardProvider.validate(card: mockValidCard, session: mockSession))
    }

    func testCardProviderValidateMethodTypeAndSession() {
        mockMethodType = mockMethodType.with(name: PaymentMethodKeys.applePay)
        XCTAssertThrowsError(try CardProvider.validateMethodTypeAndSession(paymentMethodType: mockMethodType, session: mockSession)) { error in
            XCTAssertEqual((error as? AirwallexError)?.code, .invalidPaymentMethod)
        }

        mockMethodType = mockMethodType.with(name: PaymentMethodKeys.card)
        mockMethodType = mockMethodType.with(cardSchemes: [])
        XCTAssertThrowsError(try CardProvider.validateMethodTypeAndSession(paymentMethodType: mockMethodType, session: mockSession)) { error in
            XCTAssertEqual((error as? AirwallexError)?.code, .invalidPaymentMethod)
        }

        mockMethodType = mockMethodType.with(cardSchemes: [CardBrand(rawValue: "unknown")])
        XCTAssertThrowsError(try CardProvider.validateMethodTypeAndSession(paymentMethodType: mockMethodType, session: mockSession)) { error in
            XCTAssertEqual((error as? AirwallexError)?.code, .invalidPaymentMethod)
        }

        mockMethodType = mockMethodType.with(cardSchemes: [.visa, CardBrand(rawValue: "unknown")])
        XCTAssertNoThrow(try CardProvider.validateMethodTypeAndSession(paymentMethodType: mockMethodType, session: mockSession))

        let checkoutMethod = mockMethodType.with(name: PaymentMethodKeys.card, cardSchemes: [])
        let checkoutWithNetworks = makeCheckoutSession(networks: [.visa])
        XCTAssertNoThrow(
            try CardProvider.validateMethodTypeAndSession(paymentMethodType: checkoutMethod, session: checkoutWithNetworks)
        )

        let checkoutWithMixedNetworks = makeCheckoutSession(networks: [.visa, CardBrand(rawValue: "unknown")])
        XCTAssertNoThrow(
            try CardProvider.validateMethodTypeAndSession(paymentMethodType: checkoutMethod, session: checkoutWithMixedNetworks)
        )

        let checkoutWithoutNetworks = makeCheckoutSession(networks: nil)
        XCTAssertThrowsError(
            try CardProvider.validateMethodTypeAndSession(paymentMethodType: checkoutMethod, session: checkoutWithoutNetworks)
        ) { error in
            XCTAssertEqual((error as? AirwallexError)?.code, .invalidPaymentMethod)
        }

        let checkoutWithUnknownName = makeCheckoutSession(networks: [CardBrand(rawValue: "unknown")])
        XCTAssertThrowsError(
            try CardProvider.validateMethodTypeAndSession(paymentMethodType: checkoutMethod, session: checkoutWithUnknownName)
        ) { error in
            XCTAssertEqual((error as? AirwallexError)?.code, .invalidPaymentMethod)
        }
    }

    private func makeCheckoutSession(networks: [CardBrand]?) -> Session {
        let session = Session(checkoutToken: "checkout-token")
        session.apply(
            CheckoutSessionResponse(
                sellerId: "seller",
                mode: .payment,
                status: .requested,
                expiresAt: "2026-10-26T00:00:00Z",
                configuration: .init(paymentOptions: .init(supportedCardNetworks: networks)),
                dataCollection: .init(),
                amount: 1,
                currency: "AUD",
                ipCountryCode: "AU",
                clientSecret: "secret"
            )
        )
        return session
    }

    func testCardProviderValidationWithInvalidCardNubmer() {
        let invalidCard = Card(
            number: "123",
            expiryMonth: mockValidCard.expiryMonth,
            expiryYear: mockValidCard.expiryYear,
            cvc: mockValidCard.cvc,
            name: mockValidCard.name
        )
        XCTAssertThrowsError(try CardProvider.validate(card: invalidCard, session: mockSession)) { error in
            XCTAssertEqual((error as? AirwallexError)?.code, .invalidCard)
        }
    }

    func testCardProviderValidationWithInvalidCVC() {
        let invalidCard = Card(
            number: mockValidCard.number,
            expiryMonth: mockValidCard.expiryMonth,
            expiryYear: mockValidCard.expiryYear,
            cvc: "1111",
            name: mockValidCard.name
        )
        XCTAssertThrowsError(try CardProvider.validate(card: invalidCard, session: mockSession)) { error in
            XCTAssertEqual((error as? AirwallexError)?.code, .invalidCard)
        }
    }

    func testCardProviderValidationWithInvalidExpiry() {
        let month13Card = Card(
            number: mockValidCard.number,
            expiryMonth: "13",
            expiryYear: mockValidCard.expiryYear,
            cvc: mockValidCard.cvc,
            name: mockValidCard.name
        )
        XCTAssertThrowsError(try CardProvider.validate(card: month13Card, session: mockSession)) { error in
            XCTAssertEqual((error as? AirwallexError)?.code, .invalidCard)
        }

        let month0Card = Card(
            number: mockValidCard.number,
            expiryMonth: "0",
            expiryYear: mockValidCard.expiryYear,
            cvc: mockValidCard.cvc,
            name: mockValidCard.name
        )
        XCTAssertThrowsError(try CardProvider.validate(card: month0Card, session: mockSession)) { error in
            XCTAssertEqual((error as? AirwallexError)?.code, .invalidCard)
        }

        let components = Calendar.current.dateComponents(
            Set([Calendar.Component.month, Calendar.Component.year]),
            from: Date()
        )
        var month = (components.month ?? 0)
        var year = components.year ?? 25
        if month == 0 {
            month = 12
            year -= 1
        } else {
            month -= 1
        }
        let expiredCard = Card(
            number: mockValidCard.number,
            expiryMonth: "\(month)",
            expiryYear: "\(year)",
            cvc: mockValidCard.cvc,
            name: mockValidCard.name
        )
        XCTAssertThrowsError(try CardProvider.validate(card: expiredCard, session: mockSession)) { error in
            XCTAssertEqual((error as? AirwallexError)?.code, .invalidCard)
        }
    }

    func testCardProviderValidateWithValidConsent() {
        mockMethodType = mockMethodType.with(name: PaymentMethodKeys.card)
        let validConsent = PaymentConsent(id: "cst_validConsentId")
        XCTAssertNoThrow(try CardProvider.validate(consent: validConsent, session: mockSession))
    }

    func testCardProviderValidateConsentWithEmptyId() {
        mockMethodType = mockMethodType.with(name: PaymentMethodKeys.card)
        let invalidConsent = PaymentConsent(id: "")
        XCTAssertThrowsError(try CardProvider.validate(consent: invalidConsent, session: mockSession)) { error in
            XCTAssertEqual((error as? AirwallexError)?.code, .invalidConsent)
        }
    }

    func testCardProviderValidateConsentWithRecurringSession() {
        let sessionWithConsent = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .merchant),
            returnURL: "https://example.com"
        )

        mockMethodType = mockMethodType.with(name: PaymentMethodKeys.card)

        let consentWithoutMethodId = PaymentConsent(
            id: "cst_validConsentId",
            paymentMethod: PaymentMethod(type: PaymentMethodKeys.card)
        )

        XCTAssertThrowsError(try CardProvider.validate(consent: consentWithoutMethodId, session: sessionWithConsent)) { error in
            guard let awxError = error as? AirwallexError else {
                XCTFail("Expected AirwallexError, got \(error)")
                return
            }
            XCTAssertEqual(awxError.code, .invalidConsent)
            XCTAssertTrue(awxError.message.contains("method id required"))
        }

        let consentWithMethodId = PaymentConsent(
            id: "cst_validConsentId",
            paymentMethod: PaymentMethod(type: PaymentMethodKeys.card, id: "pm_validMethodId")
        )

        XCTAssertNoThrow(try CardProvider.validate(consent: consentWithMethodId, session: sessionWithConsent))
    }

    func testCardProviderValidateConsentIdClassMethod() {
        mockMethodType = mockMethodType.with(name: PaymentMethodKeys.card)

        XCTAssertNoThrow(try CardProvider.validateSubsequentPayment(consentId: "cst_validConsentId", session: mockSession))

        XCTAssertThrowsError(try CardProvider.validateSubsequentPayment(consentId: "", session: mockSession)) { error in
            XCTAssertEqual((error as? AirwallexError)?.code, .invalidConsent)
        }

        let recurringSession = TestSessionFactory.recurringSession(
            amount: NSDecimalNumber(string: "99"),
            nextTriggeredBy: .merchant
        )

        XCTAssertThrowsError(try CardProvider.validateSubsequentPayment(consentId: "cst_validConsentId", session: recurringSession)) { error in
            XCTAssertEqual((error as? AirwallexError)?.code, .invalidConsent)
            XCTAssertTrue(error.localizedDescription.contains("transaction mode should be oneoff"))
        }
    }

    func testApplePayValidateHappyPath() {
        mockMethodType = mockMethodType.with(name: PaymentMethodKeys.applePay)
        mockMethodType = mockMethodType.with(displayName: "Apple Pay")
        mockApplePayOptions.supportedNetworks = [.visa, .masterCard]
        mockSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            applePayOptions: mockApplePayOptions
        )

        XCTAssertNoThrow(try ApplePayProvider.validate(paymentMethodType: mockMethodType, session: mockSession))
    }

    func testApplePayValidateCITNotSupported() {
        mockMethodType = mockMethodType.with(name: PaymentMethodKeys.applePay)
        mockMethodType = mockMethodType.with(displayName: "Apple Pay")
        mockMethodType = mockMethodType.with(transactionMode: .recurring)

        mockApplePayOptions.supportedNetworks = [.visa, .masterCard]
        let recurringSession = TestSessionFactory.recurringSession(
            amount: 100,
            applePayOptions: mockApplePayOptions,
            nextTriggeredBy: .customer
        )

        XCTAssertThrowsError(try ApplePayProvider.validate(paymentMethodType: mockMethodType, session: recurringSession)) { error in
            let awxError = error as? AirwallexError
            XCTAssertEqual(awxError?.code, .applePayNotSupported)
            XCTAssertEqual(awxError?.message, "CIT not supported by Apple Pay")
        }
    }

    func testApplePayValidateWithSessionTypeConversion() {
        mockMethodType = mockMethodType.with(name: PaymentMethodKeys.applePay)
        mockMethodType = mockMethodType.with(displayName: "Apple Pay")
        mockMethodType = mockMethodType.with(transactionMode: .recurring)

        mockPaymentIntent = mockPaymentIntent.with(customerId: "mock_customer_id")
        mockApplePayOptions.supportedNetworks = [.visa, .masterCard]
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            applePayOptions: mockApplePayOptions,
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .customer),
            returnURL: "https://example.com/return"
        )

        XCTAssertThrowsError(try ApplePayProvider.validate(paymentMethodType: mockMethodType, session: session)) { error in
            let awxError = error as? AirwallexError
            XCTAssertEqual(awxError?.code, .applePayNotSupported)
            XCTAssertEqual(awxError?.message, "CIT not supported by Apple Pay")
        }
    }
}

private extension PaymentMethodTypeConfig {
    func with(
        name: String? = nil,
        displayName: String? = nil,
        transactionMode: TransactionMode? = nil,
        cardSchemes: [CardBrand]? = nil
    ) -> PaymentMethodTypeConfig {
        PaymentMethodTypeConfig(
            name: name ?? self.name,
            displayName: displayName ?? self.displayName,
            transactionMode: transactionMode ?? self.transactionMode,
            active: active,
            cardSchemes: cardSchemes ?? self.cardSchemes,
            resources: resources
        )
    }
}
