//
//  PaymentSessionHandlerTests.swift
//  PaymentTests
//
//  Created by Weiping Li on 2025/3/19.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
#if canImport(AirwallexCoreSwift)
import AirwallexCoreSwift
#endif
@testable import AirwallexPayment
import UIKit
import XCTest

@MainActor
class PaymentSessionHandlerTests: XCTestCase {

    private var mockPaymentResultDelegate: MockPaymentResultDelegate!
    private var mockSession: Session!
    private var mockCustomerId = "customer_id"
    private var mockClientSecret = "client_secret"
    private var mockIntentId = "intent_id"
    private var mockPaymentIntent: AWXPaymentIntent!
    private var mockAddress: AWXAddress!
    
    private var mockSessionHandler: PaymentSessionHandler!
    
    override func setUp() {
        super.setUp()
        // Put setup code here. This method is called before the invocation of each test method in the class.
        mockPaymentResultDelegate = MockPaymentResultDelegate()
        
        mockPaymentIntent = AWXPaymentIntent()
        mockPaymentIntent.id = mockIntentId
        mockPaymentIntent.clientSecret = mockClientSecret
        mockPaymentIntent.amount = NSDecimalNumber(value: 1)
        mockPaymentIntent.currency = "AUD"
        mockSession = Session(paymentIntent: mockPaymentIntent, countryCode: "AU")

        mockAddress = AWXAddress()
        mockAddress.countryCode = "AU"
        mockAddress.state = "NSW"
        mockAddress.city = "Sydney"
        mockAddress.street = "123 Main St"
        mockAddress.postcode = "2000"
        
        AWXAPIClientConfiguration.shared().clientSecret = mockClientSecret
        
        mockSessionHandler = PaymentSessionHandler(
            session: mockSession,
            viewController: mockPaymentResultDelegate
        )
    }
    
    override func tearDown() {
        MockURLProtocol.resetMockResponses()
        super.tearDown()
    }

    override class func tearDown() {
        super.tearDown()
        AWXAPIClientConfiguration.shared().clientSecret = nil
    }

    private func makeMockAPIClient() -> AWXAPIClient {
        let sessionConfiguration = URLSessionConfiguration.ephemeral
        sessionConfiguration.protocolClasses = [MockURLProtocol.self]
        let clientConfiguration = AWXAPIClientConfiguration()
        clientConfiguration.sessionConfiguration = sessionConfiguration
        return AWXAPIClient(configuration: clientConfiguration)
    }

    func testInit() {
        let viewController = UIViewController()
        let handler = PaymentSessionHandler(
            session: mockSession,
            viewController: viewController)
        XCTAssertFalse(handler.viewController === mockPaymentResultDelegate)
        XCTAssertTrue(handler.viewController === viewController)
        XCTAssertEqual(handler.session, mockSession)
    }

    func testConvenienceInit() {
        let handler = PaymentSessionHandler(
            session: self.mockSession,
            viewController: self.mockPaymentResultDelegate
        )
        XCTAssertTrue(handler.viewController === self.mockPaymentResultDelegate)
        XCTAssertTrue(handler.session === self.mockSession)
        XCTAssertNil(mockPaymentResultDelegate.error)
    }
    
    func testConvenienceInit2() {
        let viewController = UIViewController()
        let handler = PaymentSessionHandler(
            session: mockSession,
            viewController: viewController
        )
        XCTAssertTrue(handler.viewController === viewController)
        XCTAssertTrue(handler.session === self.mockSession)
        XCTAssertNil(mockPaymentResultDelegate.error)
    }
    
    func testStartApplePayNilApplePayOptions() async {
        mockSession.applePayOptions = nil
        let result = await mockSessionHandler.startApplePay()
        guard case .failure(let error) = result,
              case ApplePayProvider.ValidationError.invalidApplePayOptions = error else {
            XCTFail("Expected ApplePayProvider.ValidationError.invalidApplePayOptions but got \(String(describing: result))")
            return
        }
    }
    
    func testStartApplePayWithInvalidMerchantID() async {
        mockSession.applePayOptions = AWXApplePayOptions(merchantIdentifier: "")
        let result = await mockSessionHandler.startApplePay()
        guard case .failure(let error) = result,
              case ApplePayProvider.ValidationError.invalidApplePayOptions = error else {
            XCTFail("Expected ApplePayProvider.ValidationError.invalidApplePayOptions but got \(String(describing: result))")
            return
        }
    }
    
    func testStartApplePayWithInvalidPaymentNetwork() async {
        mockSession.applePayOptions = AWXApplePayOptions(merchantIdentifier: "merchant_id")
        mockSession.applePayOptions?.supportedNetworks = [PKPaymentNetwork.eftpos]
        let result = await mockSessionHandler.startApplePay()
        guard case .failure(let error) = result,
              case ApplePayProvider.ValidationError.invalidApplePayOptions = error else {
            XCTFail("Expected ApplePayProvider.ValidationError.invalidApplePayOptions but got \(String(describing: result))")
            return
        }
    }

    // MARK: - Tests for canHandle method
    func testCanHandleWithInvalidTransactionMode() {
        // Setup method type with different transaction mode than session
        let methodType = AWXPaymentMethodType()
        methodType.name = "test_method"
        methodType.displayName = "Test Method"
        methodType.transactionMode = AWXPaymentTransactionModeRecurring
        
        // Session is oneoff by default
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            returnURL: "https://example.com/return"
        )
        
        // Should return false when transaction modes don't match
        XCTAssertFalse(PaymentSessionHandler.canHandle(methodType: methodType, session: session))
    }
    
    func testCanHandleWithEmptyDisplayName() {
        // Setup method type with empty display name
        let methodType = AWXPaymentMethodType()
        methodType.name = "test_method"
        methodType.displayName = "" // Empty display name
        methodType.transactionMode = AWXPaymentTransactionModeOneOff
        
        // Create matching session
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            returnURL: "https://example.com/return"
        )
        
        // Should return false when display name is empty
        XCTAssertFalse(PaymentSessionHandler.canHandle(methodType: methodType, session: session))
    }
    
    func testCanHandleWithEmptyMethodName() {
        // Setup method type with empty method name
        let methodType = AWXPaymentMethodType()
        methodType.name = "" // Empty method name
        methodType.displayName = "Test Method"
        methodType.transactionMode = AWXPaymentTransactionModeOneOff
        
        // Create matching session
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            returnURL: "https://example.com/return"
        )
        
        // Should return false when method name is empty
        XCTAssertFalse(PaymentSessionHandler.canHandle(methodType: methodType, session: session))
    }
    
    func testCanHandleWithCardPayment() {
        // Setup card payment method
        let methodType = AWXPaymentMethodType()
        methodType.name = AWXCardKey
        methodType.displayName = "Card"
        methodType.transactionMode = AWXPaymentTransactionModeOneOff
        methodType.cardSchemes = AWXCardScheme.allAvailable
        
        // Create matching session
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            returnURL: "https://example.com/return"
        )
        
        // Should return true for valid card payment method
        XCTAssertTrue(PaymentSessionHandler.canHandle(methodType: methodType, session: session))
        
        // Remove card schemes to make it invalid
        methodType.cardSchemes = []
        XCTAssertFalse(PaymentSessionHandler.canHandle(methodType: methodType, session: session))
    }
    
    func testCanHandleWithApplePay() {
        // Setup Apple Pay method
        let methodType = AWXPaymentMethodType()
        methodType.name = AWXApplePayKey
        methodType.displayName = "Apple Pay"
        methodType.transactionMode = AWXPaymentTransactionModeOneOff
        
        // Create matching session with Apple Pay options
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            applePayOptions: AWXApplePayOptions(merchantIdentifier: "merchant_id"),
            returnURL: "https://example.com/return"
        )
        session.applePayOptions = AWXApplePayOptions(merchantIdentifier: "merchant_id")
        session.applePayOptions?.supportedNetworks = [.visa, .masterCard]
        
        // Should return true for valid Apple Pay configuration
        XCTAssertTrue(PaymentSessionHandler.canHandle(methodType: methodType, session: session))
        
        // Remove Apple Pay options to make it invalid
        session.applePayOptions = nil
        XCTAssertFalse(PaymentSessionHandler.canHandle(methodType: methodType, session: session))
    }
    
    func testCanHandleWithWeChatPay() {
        // Setup WeChat Pay method
        let methodType = AWXPaymentMethodType()
        methodType.name = AWXWeChatPayKey
        methodType.displayName = "WeChat Pay"
        methodType.transactionMode = AWXPaymentTransactionModeOneOff
        methodType.resources = AWXResources()
        methodType.resources.hasSchema = true
        
        // Create matching session
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            returnURL: "https://example.com/return"
        )

        // AirwallexPaymentTests does not link AirwallexWeChatPay.
        XCTAssertFalse(PaymentSessionHandler.canHandle(methodType: methodType, session: session))
    }
    
    func testCanHandleWithDefaultProvider() {
        // Setup a generic payment method that would use the default provider
        let methodType = AWXPaymentMethodType()
        methodType.name = "some_other_method"
        methodType.displayName = "Other Payment Method"
        methodType.transactionMode = AWXPaymentTransactionModeOneOff
        methodType.resources = AWXResources()
        methodType.resources.hasSchema = true
        
        // Create matching session
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            returnURL: "https://example.com/return"
        )
        
        XCTAssertTrue(PaymentSessionHandler.canHandle(methodType: methodType, session: session))
        methodType.resources.hasSchema = false
        XCTAssertFalse(PaymentSessionHandler.canHandle(methodType: methodType, session: session))
    }
    
    // MARK: - Apple Pay Happy Path Test
    
    func testApplePayHappyPath() async {
        // Setup Apple Pay options
        mockSession.applePayOptions = AWXApplePayOptions(merchantIdentifier: "merchant.id")
        mockSession.applePayOptions?.supportedNetworks = [.visa, .masterCard]
        
        // Create mock provider factory with a success-returning MockApplePayProvider
        let mockFactory = MockProviderFactory()
        let mockApplePayProvider = MockApplePayProvider(session: mockSession,
            shouldSucceed: true)
        mockFactory.mockApplePayProvider = mockApplePayProvider
        
        // Inject mock factory into session handler
        mockSessionHandler.providerFactory = mockFactory
        
        // Start Apple Pay payment
        let result = await mockSessionHandler.startApplePay()
        XCTAssertEqual(result.status, .success)
        XCTAssertNil(result.error)
        
        // Verify the mock provider was used
        XCTAssertTrue(mockFactory.applePayProviderCalled)
        XCTAssertTrue(mockApplePayProvider.startPaymentCalled)
    }
    // MARK: - Card Payment Happy Path Test
    
    func testCardPaymentHappyPath() async {
        // Create valid card and billing info
        let card = AWXCard(
            name: "John Doe",
            cardNumber: "4111111111111111",
            expiryMonth: "12",
            expiryYear: "33",
            cvc: "123"
        )
        
        let billing = AWXPlaceDetails()
        billing.firstName = "John"
        billing.lastName = "Doe"
        billing.address = mockAddress
        
        // Create mock provider factory with a success-returning MockCardProvider
        let mockFactory = MockProviderFactory()
        let mockCardProvider = MockCardProvider(
            session: mockSession,
            shouldSucceed: true
        )
        mockFactory.mockCardProvider = mockCardProvider
        
        // Inject mock factory into session handler
        mockSessionHandler.providerFactory = mockFactory
        
        let result = await mockSessionHandler.startCardPayment(with: card, billing: billing)
        XCTAssertEqual(result.status, .success)
        XCTAssertNil(result.error)
        XCTAssertNil(mockPaymentResultDelegate.status)
        
        // Verify the mock provider was used
        XCTAssertTrue(mockFactory.cardProviderCalled)
        XCTAssertTrue(mockCardProvider.startPaymentCalled)
        XCTAssertEqual(mockCardProvider.lastCardUsed?.number, card.number)
        XCTAssertEqual(mockCardProvider.lastBillingUsed?.firstName, billing.firstName)
    }
    
    // MARK: - Consent Payment Happy Path Test
    
    func testConsentPaymentHappyPath() async {
        // Create valid consent
        let consent = AWXPaymentConsent()
        consent.id = "cst_123456789"
        
        // Create mock provider factory with a success-returning MockCardProvider
        let mockFactory = MockProviderFactory()
        let mockCardProvider = MockCardProvider(
            session: mockSession,
            shouldSucceed: true
        )
        mockFactory.mockCardProvider = mockCardProvider
        
        // Inject mock factory into session handler
        mockSessionHandler.providerFactory = mockFactory
        
        let result = await mockSessionHandler.startConsentPayment(with: consent)
        XCTAssertEqual(result.status, .success)
        XCTAssertNil(result.error)
        XCTAssertNil(mockPaymentResultDelegate.status)
        
        // Verify the mock provider was used
        XCTAssertTrue(mockFactory.cardProviderCalled)
        XCTAssertTrue(mockCardProvider.startConsentPaymentCalled)
        XCTAssertEqual(mockCardProvider.lastConsentUsed?.id, consent.id)
    }
    
    func testConsentPaymentHappyPathWithID() async {
        // Create valid consent
        let consent = AWXPaymentConsent()
        consent.id = "cst_123456789"
        
        // Create mock provider factory with a success-returning MockCardProvider
        let mockFactory = MockProviderFactory()
        let mockCardProvider = MockCardProvider(
            session: mockSession,
            shouldSucceed: true
        )
        mockFactory.mockCardProvider = mockCardProvider
        
        // Inject mock factory into session handler
        mockSessionHandler.providerFactory = mockFactory
        
        let result = await mockSessionHandler.startConsentPayment(withId: consent.id)
        XCTAssertEqual(result.status, .success)
        XCTAssertNil(result.error)
        XCTAssertNil(mockPaymentResultDelegate.status)
        
        // Verify the mock provider was used
        XCTAssertTrue(mockFactory.cardProviderCalled)
        XCTAssertTrue(mockCardProvider.startConsentPaymentCalled)
        XCTAssertEqual(mockCardProvider.lastConsentIdUsed, consent.id)
    }
    
    // MARK: - Redirect Payment Happy Path Test
    
    func testRedirectPaymentHappyPath() async {
        // Create mock provider factory with a success-returning MockRedirectProvider
        let mockFactory = MockProviderFactory()
        let mockRedirectProvider = MockRedirectProvider(
            session: mockSession,
            shouldSucceed: true
        )
        mockFactory.mockRedirectProvider = mockRedirectProvider

        // Inject mock factory into session handler
        mockSessionHandler.providerFactory = mockFactory

        let result = await mockSessionHandler.startRedirectPayment(with: "wechatpay", additionalInfo: ["key": "value"])

        XCTAssertEqual(result.status, .success)
        XCTAssertNil(result.error)
        XCTAssertNil(mockPaymentResultDelegate.status)

        // Verify the mock provider was used
        XCTAssertTrue(mockFactory.redirectProviderCalled)
        XCTAssertTrue(mockRedirectProvider.startPaymentCalled)
        XCTAssertEqual(mockRedirectProvider.lastPaymentMethodUsed, "wechatpay")
        XCTAssertEqual(mockRedirectProvider.lastAdditionalInfoUsed, ["key": "value"])
    }

    func testRedirectPaymentRecurringUsesRedirectProviderOnly() async {
        mockPaymentIntent.customerId = mockCustomerId
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .merchantType),
            returnURL: "https://example.com"
        )
        let handler = PaymentSessionHandler(
            session: session,
            viewController: mockPaymentResultDelegate
        )
        let mockFactory = MockProviderFactory()
        let mockRedirectProvider = MockRedirectProvider(
            session: session,
            shouldSucceed: true
        )
        mockFactory.mockRedirectProvider = mockRedirectProvider
        handler.providerFactory = mockFactory

        let result = await handler.startRedirectPayment(with: "paypal", additionalInfo: nil)

        XCTAssertEqual(result.status, .success)
        XCTAssertTrue(mockFactory.redirectProviderCalled)
        XCTAssertFalse(mockFactory.cardProviderCalled)
        XCTAssertFalse(mockFactory.applePayProviderCalled)
        XCTAssertTrue(mockRedirectProvider.startPaymentCalled)
        XCTAssertEqual(mockRedirectProvider.lastPaymentMethodUsed, "paypal")
    }
}
