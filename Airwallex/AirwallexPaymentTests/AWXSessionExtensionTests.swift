//
//  AWXSessionExtensionTests.swift
//  PaymentTests
//
//  Created by Weiping Li on 2025/3/25.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexCoreSwift
@testable import AirwallexPayment
import PassKit
import UIKit
import XCTest

class AWXSessionExtensionTests: XCTestCase {
    
    private var mockPaymentIntent: AWXPaymentIntent!
    private var mockCustomerId = "customer_id"
    private var mockClientSecret = "client_secret"
    private var mockIntentId = "intent_id"
    
    override func setUpWithError() throws {
        try super.setUpWithError()
        mockPaymentIntent = AWXPaymentIntent()
        mockPaymentIntent.customerId = mockCustomerId
        mockPaymentIntent.clientSecret = mockClientSecret
        mockPaymentIntent.id = mockIntentId
        mockPaymentIntent.amount = NSDecimalNumber(value: 1)
        mockPaymentIntent.currency = "AUD"
    }
    
    func testValidateSession() {
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            returnURL: URLStrings.threeDSReturnURL
        )
        XCTAssertNoThrow(try session.validate())
    }
    
    func testValidateSessionRecurring() {
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            paymentConsentOptions: .init(nextTriggeredBy: .customer),
            returnURL: URLStrings.threeDSReturnURL
        )
        XCTAssertNoThrow(try session.validate())
    }
    
    func testValidateSessionRecurringWithoutCustomerID() {
        mockPaymentIntent.customerId = nil
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            paymentConsentOptions: .init(nextTriggeredBy: .customer),
            returnURL: URLStrings.threeDSReturnURL
        )
        XCTAssertThrowsError(try session.validate())
    }

    func testValidateSessionWithEmptyCustomerId() {
        mockPaymentIntent.customerId = ""
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            returnURL: URLStrings.threeDSReturnURL
        )

        XCTAssertThrowsError(try session.validate()) { error in
            guard case Session.ValidationError.invalidCustomerId(_) = error else {
                XCTFail("Expected invalidCustomerId error, got: \(error.localizedDescription)")
                return
            }
        }
    }

    func testValidateSessionAmount() {
        mockPaymentIntent.amount = NSDecimalNumber(0)
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            returnURL: URLStrings.threeDSReturnURL
        )
        XCTAssertThrowsError(try session.validate())
    }
    
    func testValidateCheckoutSessionWithoutClientSecret() {
        let session = Session(checkoutToken: "checkout-token", countryCode: "AU")
        session.apply(makeCheckoutResponse(currency: "AUD", ipCountryCode: "AU"))

        XCTAssertThrowsError(try session.validate()) { error in
            guard case Session.ValidationError.invalidPaymentIntent = error else {
                XCTFail("Expected invalidPaymentIntent error, got: \(error.localizedDescription)")
                return
            }
        }
    }

    func testValidateCheckoutSessionWithoutToken() {
        let session = Session(checkoutToken: "", countryCode: "AU")
        session.apply(makeCheckoutResponse(currency: "AUD", ipCountryCode: "AU", clientSecret: "pa-secret"))

        XCTAssertFalse(session.isCheckoutSession)
        XCTAssertThrowsError(try session.validate()) { error in
            guard case Session.ValidationError.invalidData = error else {
                XCTFail("Expected invalidData error, got: \(error.localizedDescription)")
                return
            }
        }
    }

    func testValidateCheckoutSession() {
        let session = Session(checkoutToken: "checkout-token", countryCode: "AU")
        session.apply(makeCheckoutResponse(currency: "AUD", ipCountryCode: "AU", clientSecret: "pa-secret"))
        XCTAssertNoThrow(try session.validate())
    }

    func testValidateSessionWithCurrencyMismatch() {
        // Test line 105: Currency mismatch between payment intent and terms of use
        mockPaymentIntent.currency = "USD"

        let termsOfUse = TermsOfUse(
            paymentAmountType: .fixed,
            paymentCurrency: "AUD"  // Different from payment intent currency
        )

        let consentOptions = PaymentConsentOptions(
            nextTriggeredBy: .merchant,
            termsOfUse: termsOfUse
        )

        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            paymentConsentOptions: consentOptions,
            returnURL: URLStrings.threeDSReturnURL
        )

        XCTAssertThrowsError(try session.validate()) { error in
            guard case Session.ValidationError.invalidData(let message) = error else {
                XCTFail("Expected invalidData error, got: \(error.localizedDescription)")
                return
            }
            XCTAssertEqual(message, "There is a currency mismatch between the payment intent and the terms of use")
        }
    }

    func testValidateSessionWithMatchingCurrency() {
        // Test that validation passes when currencies match
        mockPaymentIntent.currency = "USD"

        let termsOfUse = TermsOfUse(
            paymentAmountType: .fixed,
            paymentCurrency: "USD"  // Same as payment intent currency
        )

        let consentOptions = PaymentConsentOptions(
            nextTriggeredBy: .merchant,
            termsOfUse: termsOfUse
        )

        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            paymentConsentOptions: consentOptions,
            returnURL: URLStrings.threeDSReturnURL
        )

        XCTAssertNoThrow(try session.validate())
    }

    func testIsExpressCheckout() {
        // Test with payment intent provider - should be express checkout
        let provider = MockPaymentIntentProvider(
            customerId: mockCustomerId,
            currency: "AUD",
            amount: NSDecimalNumber(value: 100)
        )

        let sessionWithProvider = Session(
            paymentIntentProvider: provider,
            countryCode: "AU",
            returnURL: URLStrings.threeDSReturnURL
        )

        XCTAssertTrue(sessionWithProvider.isExpressCheckout)

        // Test with payment intent - should not be express checkout
        let sessionWithIntent = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            returnURL: URLStrings.threeDSReturnURL
        )

        XCTAssertFalse(sessionWithIntent.isExpressCheckout)
    }

    // MARK: - shouldShowPayAsCta Tests

    func testShouldShowPayAsCta_SessionWithPositiveAmount() {
        mockPaymentIntent.amount = NSDecimalNumber(value: 100)
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            returnURL: URLStrings.threeDSReturnURL
        )

        XCTAssertTrue(session.shouldShowPayAsCta)
    }

    func testShouldShowPayAsCta_SessionWithZeroAmount() {
        mockPaymentIntent.amount = NSDecimalNumber(value: 0)
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            returnURL: URLStrings.threeDSReturnURL
        )

        XCTAssertFalse(session.shouldShowPayAsCta)
    }

    func testShouldShowPayAsCta_SessionWithProviderPositiveAmount() {
        let provider = MockPaymentIntentProvider(
            customerId: mockCustomerId,
            currency: "AUD",
            amount: NSDecimalNumber(value: 100)
        )

        let session = Session(
            paymentIntentProvider: provider,
            countryCode: "AU",
            returnURL: URLStrings.threeDSReturnURL
        )

        XCTAssertTrue(session.shouldShowPayAsCta)
    }

    func testShouldShowPayAsCta_SessionWithProviderZeroAmount() {
        let provider = MockPaymentIntentProvider(
            customerId: mockCustomerId,
            currency: "AUD",
            amount: NSDecimalNumber(value: 0)
        )

        let session = Session(
            paymentIntentProvider: provider,
            countryCode: "AU",
            returnURL: URLStrings.threeDSReturnURL
        )

        XCTAssertFalse(session.shouldShowPayAsCta)
    }

    func testShouldShowPayAsCta_SessionRecurringWithPositiveAmount() {
        mockPaymentIntent.amount = NSDecimalNumber(value: 100)
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            paymentConsentOptions: .init(nextTriggeredBy: .customer),
            returnURL: URLStrings.threeDSReturnURL
        )

        XCTAssertTrue(session.shouldShowPayAsCta)
    }

    func testMakePaymentRequestOrError() throws {
        let options = AWXApplePayOptions(merchantIdentifier: "merchant.com.test")
        options.totalPriceLabel = "Airwallex"
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            applePayOptions: options
        )
        let request = try session.makePaymentRequestOrError()
        XCTAssertEqual(request.merchantIdentifier, "merchant.com.test")
        XCTAssertEqual(request.countryCode, "AU")
        XCTAssertEqual(request.currencyCode, "AUD")
        XCTAssertEqual(request.paymentSummaryItems.first?.amount, mockPaymentIntent.amount)
        XCTAssertEqual(request.paymentSummaryItems.first?.label, "Airwallex")
    }

    func testMakePaymentRequestOrErrorMissingOptions() {
        let session = Session(paymentIntent: mockPaymentIntent, countryCode: "AU")
        XCTAssertThrowsError(try session.makePaymentRequestOrError())
    }
}

private func makeCheckoutResponse(
    currency: String? = nil,
    ipCountryCode: String? = nil,
    clientSecret: String? = nil
) -> RequestCheckoutResponse {
    RequestCheckoutResponse(
        sellerId: "seller",
        uiMode: "HOSTED",
        mode: .payment,
        status: .requested,
        expiresAt: "2026-10-26T00:00:00Z",
        currency: currency,
        ipCountryCode: ipCountryCode,
        clientSecret: clientSecret,
        configuration: .init(),
        dataCollection: .init(
            billingAddress: false,
            name: false,
            email: false,
            phoneNumber: false,
            taxId: false
        )
    )
}
