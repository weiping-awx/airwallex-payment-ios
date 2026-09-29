
//
//  SessionTests.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 2025/8/29.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import XCTest
#if canImport(AirwallexPayment)
@testable import AirwallexPayment
#endif
import AirwallexCore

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

    // MARK: - EnsurePaymentIntent Tests

    func testEnsurePaymentIntent_withExistingIntent() async throws {
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )

        // Should return existing intent without creating a new one
        let intent = try await session.ensurePaymentIntent()
        XCTAssertEqual(intent, mockPaymentIntent)
        XCTAssertEqual(intent.id, mockIntentId)
    }

    func testEnsurePaymentIntent_withProvider() async throws {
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

        // Verify no intent exists initially
        XCTAssertNil(session.paymentIntent)

        // Ensure payment intent - should create one from provider
        let intent = try await session.ensurePaymentIntent()
        XCTAssertNotNil(intent)
        XCTAssertEqual(intent.customerId, mockCustomerId)
        XCTAssertEqual(intent.currency, "AUD")
        XCTAssertEqual(intent.amount, NSDecimalNumber(value: 100))

        // Verify the intent is cached
        XCTAssertEqual(session.paymentIntent, intent)

        // Second call should return cached intent
        let cachedIntent = try await session.ensurePaymentIntent()
        XCTAssertEqual(cachedIntent, intent)
    }

    func testEnsurePaymentIntent_providerThrowsError() async {
        let provider = MockPaymentIntentProviderWithError()

        let session = Session(
            paymentIntentProvider: provider,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )

        do {
            _ = try await session.ensurePaymentIntent()
            XCTFail("Should throw error when provider fails")
        } catch {
            XCTAssertNotNil(error)
        }
    }

    func testEnsurePaymentIntent_noIntentOrProvider() async {
        // Test line 216: When both paymentIntent and paymentIntentProvider are nil
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )

        // Use reflection to set both paymentIntent and paymentIntentProvider to nil
        session.setValue(nil, forKey: "paymentIntent")
        session.setValue(nil, forKey: "paymentIntentProvider")

        do {
            _ = try await session.ensurePaymentIntent()
            XCTFail("Should throw error when both intent and provider are nil")
        } catch let error as NSError {
            XCTAssertEqual(error.domain, AWXSDKErrorDomain)
            XCTAssertEqual(error.code, -1)
            XCTAssertEqual(
                error.userInfo[NSLocalizedDescriptionKey] as? String,
                "Payment intent not available. Either provide a payment intent or a provider."
            )
        }
    }

    // MARK: - Language Tests

    func testLanguageResolverNegotiatesSupportedRegionalAndScriptValues() {
        XCTAssertEqual(resolvePaymentLanguage("ja"), .japanese)
        XCTAssertEqual(resolvePaymentLanguage("ja-JP"), .japanese)
        XCTAssertEqual(resolvePaymentLanguage("pt-BR"), .portugueseBrazil)
        XCTAssertEqual(resolvePaymentLanguage("zh-Hant-TW"), .chineseTraditional)
    }

    func testLanguageResolverTrimsWithoutMutatingRawSessionLang() {
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: mockCountryCode,
            lang: "  ja-JP \n"
        )

        XCTAssertEqual(session.resolvedPaymentLanguage, .japanese)
        XCTAssertEqual(session.lang, "  ja-JP \n")
    }

    func testLanguageResolverUsesAppPreferenceForNilOrEmptyAndEnglishForUnsupported() {
        let expected = Bundle.preferredLocalizations(
            from: Bundle.payment.localizations,
            forPreferences: Bundle.main.preferredLocalizations
        ).first.flatMap(AWXPaymentLanguage.init(rawValue:)) ?? .english

        XCTAssertEqual(resolvePaymentLanguage(nil), expected)
        XCTAssertEqual(resolvePaymentLanguage(""), expected)
        XCTAssertEqual(resolvePaymentLanguage(" \n "), expected)
        XCTAssertEqual(resolvePaymentLanguage("not-a-supported-language"), .english)
    }
}
