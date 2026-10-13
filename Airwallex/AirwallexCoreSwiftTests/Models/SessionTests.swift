
//
//  SessionTests.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 2025/8/29.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexCoreSwift
import XCTest

final class SessionTests: XCTestCase {
    
    private var mockPaymentIntent: AWXPaymentIntent!
    private var mockCustomerId = "customer_id"
    private var mockClientSecret = "client_secret"
    private var mockIntentId = "intent_id"
    private var mockCountryCode = "AU"
    private var mockReturnURL = "https://airwallex.com/return"
    private var mockBillingContactFields: RequiredBillingContactFields = [.name, .address]
    private var mockPaymentMethods = [AWXCardKey, AWXWeChatPayKey]
    
    override func setUpWithError() throws {
        try super.setUpWithError()
        
        // Create a mock payment intent
        mockPaymentIntent = AWXPaymentIntent()
        mockPaymentIntent.customerId = mockCustomerId
        mockPaymentIntent.clientSecret = mockClientSecret
        mockPaymentIntent.id = mockIntentId
        mockPaymentIntent.amount = NSDecimalNumber(value: 100)
        mockPaymentIntent.currency = "AUD"
    }
    
    // MARK: - Initialization Tests
    
    func testInit_withDefaultParameters() {
        // Test initializing with default parameters
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )
        
        // Verify properties set from initializer
        XCTAssertEqual(session.paymentIntent, mockPaymentIntent)
        XCTAssertNil(session.paymentConsentOptions)
        XCTAssertTrue(session.autoCapture)
        XCTAssertTrue(session.autoSaveCardForFuturePayments)
        XCTAssertEqual(session.countryCode, mockCountryCode)
        XCTAssertEqual(session.returnURL, mockReturnURL)
        XCTAssertFalse(session.hidePaymentConsents)
        XCTAssertNil(session.lang)
        XCTAssertEqual(session.requiredBillingContactFields, .name)
        XCTAssertNil(session.billing)
        XCTAssertNil(session.applePayOptions)
        XCTAssertNil(session.paymentMethods)
    }
    
    func testInit_withCheckoutToken() {
        let session = Session(
            checkoutToken: "checkout-token",
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )

        XCTAssertEqual(session.checkoutToken, "checkout-token")
        XCTAssertNil(session.paymentIntent)
        XCTAssertNil(session.paymentIntentProvider)
        XCTAssertEqual(session.countryCode, mockCountryCode)
        XCTAssertEqual(session.returnURL, mockReturnURL)
    }

    func testInit_withCustomParameters() {
        // Test initializing with custom parameters
        let consentOptions = PaymentConsentOptions(nextTriggeredBy: .merchantType, merchantTriggerReason: .scheduled)
        let applePayOptions = AWXApplePayOptions()
        let billing = AWXPlaceDetails()
        // Use the mockBillingContactFields for consistency
        
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: mockCountryCode,
            applePayOptions: applePayOptions,
            autoCapture: false,
            autoSaveCardForFuturePayments: false,
            billing: billing,
            hidePaymentConsents: true,
            lang: "zh-Hans",
            paymentMethods: mockPaymentMethods,
            paymentConsentOptions: consentOptions,
            requiredBillingContactFields: mockBillingContactFields,
            returnURL: mockReturnURL
        )
        
        // Verify properties set from initializer
        XCTAssertEqual(session.paymentIntent, mockPaymentIntent)
        XCTAssertEqual(session.paymentConsentOptions?.nextTriggeredBy, consentOptions.nextTriggeredBy)
        XCTAssertEqual(session.paymentConsentOptions?.merchantTriggerReason, consentOptions.merchantTriggerReason)
        XCTAssertFalse(session.autoCapture)
        XCTAssertFalse(session.autoSaveCardForFuturePayments)
        XCTAssertEqual(session.countryCode, mockCountryCode)
        XCTAssertEqual(session.returnURL, mockReturnURL)
        XCTAssertTrue(session.hidePaymentConsents)
        XCTAssertEqual(session.lang, "zh-Hans")
        XCTAssertEqual(session.requiredBillingContactFields, mockBillingContactFields)
        XCTAssertEqual(session.billing, billing)
        XCTAssertEqual(session.applePayOptions, applePayOptions)
        XCTAssertEqual(session.paymentMethods, mockPaymentMethods)
    }
    
    // MARK: - PaymentIntentProvider Initialization Tests

    func testInit_withPaymentIntentProvider_defaultParameters() {
        // Create a mock payment intent provider
        let provider = MockPaymentIntentProvider(
            customerId: mockCustomerId,
            currency: "AUD",
            amount: NSDecimalNumber(value: 100)
        )

        let session = Session(
            paymentIntentProvider: provider,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )

        // Verify properties set from initializer
        XCTAssertNil(session.paymentIntent)
        XCTAssertNotNil(session.paymentIntentProvider)
        XCTAssertNil(session.paymentConsentOptions)
        XCTAssertTrue(session.autoCapture)
        XCTAssertTrue(session.autoSaveCardForFuturePayments)
        XCTAssertEqual(session.countryCode, mockCountryCode)
        XCTAssertEqual(session.returnURL, mockReturnURL)
        XCTAssertFalse(session.hidePaymentConsents)
        XCTAssertNil(session.lang)
        XCTAssertEqual(session.requiredBillingContactFields, .name)
        XCTAssertNil(session.billing)
        XCTAssertNil(session.applePayOptions)
        XCTAssertNil(session.paymentMethods)
    }

    func testInit_withPaymentIntentProvider_customParameters() {
        // Create a mock payment intent provider
        let provider = MockPaymentIntentProvider(
            customerId: mockCustomerId,
            currency: "AUD",
            amount: NSDecimalNumber(value: 100)
        )

        let consentOptions = PaymentConsentOptions(nextTriggeredBy: .merchantType, merchantTriggerReason: .scheduled)
        let applePayOptions = AWXApplePayOptions()
        let billing = AWXPlaceDetails()

        let session = Session(
            paymentIntentProvider: provider,
            countryCode: mockCountryCode,
            applePayOptions: applePayOptions,
            autoCapture: false,
            autoSaveCardForFuturePayments: false,
            billing: billing,
            hidePaymentConsents: true,
            lang: "zh-Hans",
            paymentMethods: mockPaymentMethods,
            paymentConsentOptions: consentOptions,
            requiredBillingContactFields: mockBillingContactFields,
            returnURL: mockReturnURL
        )

        // Verify properties set from initializer
        XCTAssertNil(session.paymentIntent)
        XCTAssertNotNil(session.paymentIntentProvider)
        XCTAssertEqual(session.paymentConsentOptions?.nextTriggeredBy, consentOptions.nextTriggeredBy)
        XCTAssertEqual(session.paymentConsentOptions?.merchantTriggerReason, consentOptions.merchantTriggerReason)
        XCTAssertFalse(session.autoCapture)
        XCTAssertFalse(session.autoSaveCardForFuturePayments)
        XCTAssertEqual(session.countryCode, mockCountryCode)
        XCTAssertEqual(session.returnURL, mockReturnURL)
        XCTAssertTrue(session.hidePaymentConsents)
        XCTAssertEqual(session.lang, "zh-Hans")
        XCTAssertEqual(session.requiredBillingContactFields, mockBillingContactFields)
        XCTAssertEqual(session.billing, billing)
        XCTAssertEqual(session.applePayOptions, applePayOptions)
        XCTAssertEqual(session.paymentMethods, mockPaymentMethods)
    }

    // MARK: - Overridden Methods Tests

    func testCustomerId() {
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )
        
        XCTAssertEqual(session.customerId, mockCustomerId)
        
        // Test when customerId is nil
        mockPaymentIntent.customerId = nil
        XCTAssertNil(session.customerId)
    }
    
    func testCurrency() {
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )
        
        XCTAssertEqual(session.currency, "AUD")
    }
    
    func testAmount() {
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )
        
        XCTAssertEqual(session.amount, mockPaymentIntent.amount)
    }
    
    func testPaymentIntentId() {
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )
        
        XCTAssertEqual(session.paymentIntentId, mockIntentId)
    }
    
    func testTransactionMode_oneOff() {
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )
        
        XCTAssertEqual(session.transactionMode, AWXPaymentTransactionModeOneOff)
    }
    
    func testTransactionMode_recurring() {
        let consentOptions = PaymentConsentOptions(nextTriggeredBy: .merchantType)
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: mockCountryCode,
            paymentConsentOptions: consentOptions,
            returnURL: mockReturnURL
        )

        XCTAssertEqual(session.transactionMode, AWXPaymentTransactionModeRecurring)
    }

    func testCustomerId_withProvider() {
        let provider = MockPaymentIntentProvider(
            customerId: mockCustomerId,
            currency: "AUD",
            amount: NSDecimalNumber(value: 100)
        )

        let session = Session(
            paymentIntentProvider: provider,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )

        XCTAssertEqual(session.customerId, mockCustomerId)

        // Test with nil customerId
        let providerWithoutCustomer = MockPaymentIntentProvider(
            customerId: nil,
            currency: "AUD",
            amount: NSDecimalNumber(value: 100)
        )

        let sessionWithoutCustomer = Session(
            paymentIntentProvider: providerWithoutCustomer,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )

        XCTAssertNil(sessionWithoutCustomer.customerId)
    }

    func testCurrency_withProvider() {
        let provider = MockPaymentIntentProvider(
            customerId: mockCustomerId,
            currency: "USD",
            amount: NSDecimalNumber(value: 100)
        )

        let session = Session(
            paymentIntentProvider: provider,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )

        XCTAssertEqual(session.currency, "USD")
    }

    func testPaymentIntentId_withProvider() {
        let provider = MockPaymentIntentProvider(
            customerId: mockCustomerId,
            currency: "AUD",
            amount: NSDecimalNumber(value: 100)
        )

        let session = Session(
            paymentIntentProvider: provider,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )

        // Should return nil before payment intent is created
        XCTAssertNil(session.paymentIntentId)
    }

    func testTransactionMode_withProvider_oneOff() {
        let provider = MockPaymentIntentProvider(
            customerId: mockCustomerId,
            currency: "AUD",
            amount: NSDecimalNumber(value: 100)
        )

        let session = Session(
            paymentIntentProvider: provider,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )

        XCTAssertEqual(session.transactionMode, AWXPaymentTransactionModeOneOff)
    }

    func testTransactionMode_withProvider_recurring() {
        let provider = MockPaymentIntentProvider(
            customerId: mockCustomerId,
            currency: "AUD",
            amount: NSDecimalNumber(value: 100)
        )

        let consentOptions = PaymentConsentOptions(nextTriggeredBy: .merchantType)
        let session = Session(
            paymentIntentProvider: provider,
            countryCode: mockCountryCode,
            paymentConsentOptions: consentOptions,
            returnURL: mockReturnURL
        )

        XCTAssertEqual(session.transactionMode, AWXPaymentTransactionModeRecurring)
    }
}
