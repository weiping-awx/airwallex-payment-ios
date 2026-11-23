//
//  AWXSessionExtensionTests.swift
//  PaymentTests
//
//  Created by Weiping Li on 2025/3/25.
//  Copyright © 2025 Airwallex. All rights reserved.
//

@testable import AirwallexCore
@testable import AirwallexPayment
import PassKit
import UIKit
import XCTest

class AWXSessionExtensionTests: XCTestCase {
    
    private var mockPaymentIntent: PaymentIntent!
    private var mockCustomerId = "customer_id"
    private var mockClientSecret = "client_secret"
    private var mockIntentId = "intent_id"
    
    override func setUpWithError() throws {
        try super.setUpWithError()
        mockPaymentIntent = PaymentIntent(
            id: mockIntentId,
            status: .requiresPaymentMethod,
            amount: 1,
            currency: "AUD",
            customerId: mockCustomerId,
            clientSecret: mockClientSecret
        )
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
        mockPaymentIntent = mockPaymentIntent.with(clearCustomerId: true)
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            paymentConsentOptions: .init(nextTriggeredBy: .customer),
            returnURL: URLStrings.threeDSReturnURL
        )
        XCTAssertThrowsError(try session.validate())
    }

    func testValidateSessionWithEmptyCustomerId() {
        mockPaymentIntent = mockPaymentIntent.with(customerId: "")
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
        mockPaymentIntent = mockPaymentIntent.with(amount: 0)
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            returnURL: URLStrings.threeDSReturnURL
        )
        XCTAssertThrowsError(try session.validate())
    }
    
    func testValidateCheckoutSessionWithoutClientSecret() {
        let session = Session(checkoutToken: "checkout-token")
        session.apply(makeCheckoutResponse(currency: "AUD", ipCountryCode: "AU"))

        XCTAssertThrowsError(try session.validate()) { error in
            guard case Session.ValidationError.invalidPaymentIntent = error else {
                XCTFail("Expected invalidPaymentIntent error, got: \(error.localizedDescription)")
                return
            }
        }
    }

    func testValidateCheckoutSessionWithoutToken() {
        let session = Session(checkoutToken: "")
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
        let session = Session(checkoutToken: "checkout-token")
        session.apply(makeCheckoutResponse(currency: "AUD", ipCountryCode: "AU", clientSecret: "pa-secret"))
        XCTAssertNoThrow(try session.validate())
    }

    func testValidateSessionWithCurrencyMismatch() {
        // Test line 105: Currency mismatch between payment intent and terms of use
        mockPaymentIntent = mockPaymentIntent.with(currency: "USD")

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
        mockPaymentIntent = mockPaymentIntent.with(currency: "USD")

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
        mockPaymentIntent = mockPaymentIntent.with(amount: 100)
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            returnURL: URLStrings.threeDSReturnURL
        )

        XCTAssertTrue(session.shouldShowPayAsCta)
    }

    func testShouldShowPayAsCta_SessionWithZeroAmount() {
        mockPaymentIntent = mockPaymentIntent.with(amount: 0)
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
        mockPaymentIntent = mockPaymentIntent.with(amount: 100)
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            paymentConsentOptions: .init(nextTriggeredBy: .customer),
            returnURL: URLStrings.threeDSReturnURL
        )

        XCTAssertTrue(session.shouldShowPayAsCta)
    }

    func testMakePaymentRequestOrError() throws {
        var options = ApplePayOptions(merchantIdentifier: "merchant.com.test")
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
        XCTAssertEqual(request.paymentSummaryItems.first?.amount, NSDecimalNumber(decimal: mockPaymentIntent.amount ?? 0))
        XCTAssertEqual(request.paymentSummaryItems.first?.label, "Airwallex")
    }

    func testMakePaymentRequestOrErrorMissingOptions() {
        let session = Session(paymentIntent: mockPaymentIntent, countryCode: "AU")
        XCTAssertThrowsError(try session.makePaymentRequestOrError())
    }

    func testTotalAmountText() {
        mockPaymentIntent = mockPaymentIntent.with(amount: Decimal(string: "1234.56")!, currency: "USD")
        let usSession = Session(paymentIntent: mockPaymentIntent, countryCode: "US", lang: "en")
        XCTAssertEqual(usSession.totalAmountText, "$1,234.56")

        let auSession = Session(
            paymentIntent: mockPaymentIntent.with(amount: Decimal(string: "1234.56")!, currency: "AUD"),
            countryCode: "AU",
            lang: "en"
        )
        XCTAssertEqual(auSession.totalAmountText, "$1,234.56")

        let germanSession = Session(
            paymentIntent: mockPaymentIntent.with(amount: Decimal(string: "1234.56")!, currency: "EUR"),
            countryCode: "DE",
            lang: "de"
        )
        XCTAssertTrue(germanSession.totalAmountText.contains("1.234,56"), "Got: \(germanSession.totalAmountText)")
        XCTAssertTrue(germanSession.totalAmountText.contains("€"), "Got: \(germanSession.totalAmountText)")

        let brSession = Session(
            paymentIntent: mockPaymentIntent.with(amount: Decimal(string: "1234.56")!, currency: "BRL"),
            countryCode: "BR",
            lang: "pt-BR"
        )
        XCTAssertTrue(brSession.totalAmountText.contains("1.234,56"), "Got: \(brSession.totalAmountText)")

        // Unknown currency code preserves code and language formatting
        let unknownFormatted = Decimal(string: "99.5")!.formattedCurrency(code: "ZZZ", language: .english)
        XCTAssertTrue(unknownFormatted.contains("ZZZ"), "Got: \(unknownFormatted)")
        XCTAssertTrue(unknownFormatted.contains("99.50"), "Got: \(unknownFormatted)")
    }
}

private func makeCheckoutResponse(
    currency: String? = nil,
    ipCountryCode: String? = nil,
    clientSecret: String? = nil
) -> CheckoutSessionResponse {
    CheckoutSessionResponse(
        sellerId: "seller",
        uiMode: "HOSTED",
        mode: .payment,
        status: .requested,
        expiresAt: "2026-10-26T00:00:00Z",
        configuration: .init(),
        dataCollection: .init(
            billingAddress: false,
            name: false,
            email: false,
            phoneNumber: false,
            taxId: false
        ),
        currency: currency,
        ipCountryCode: ipCountryCode,
        clientSecret: clientSecret
    )
}
