//
//  PaymentContextCheckoutTests.swift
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
import PassKit
import UIKit
import XCTest

@MainActor
class PaymentContextCheckoutTests: XCTestCase {

    private var mockPaymentResultDelegate: MockPaymentResultDelegate!
    private var mockSession: Session!
    private var mockCustomerId = "customer_id"
    private var mockClientSecret = "client_secret"
    private var mockIntentId = "intent_id"
    private var mockPaymentIntent: AWXPaymentIntent!
    private var mockAddress: AWXAddress!
    
    private var context: PaymentContext!
    
    override func setUpWithError() throws {
        try super.setUpWithError()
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
        
        context = PaymentContext(session: mockSession, hostViewController: mockPaymentResultDelegate)
    }

    func testStartApplePayNilApplePayOptions() async {
        let result = await context.startApplePay()
        guard case .failure(let error) = result,
              case ApplePayProvider.ValidationError.invalidApplePayOptions = error else {
            XCTFail("Expected ApplePayProvider.ValidationError.invalidApplePayOptions but got \(String(describing: result))")
            return
        }
    }
    
    func testStartApplePayWithInvalidMerchantID() async throws {
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            applePayOptions: ApplePayOptions(merchantIdentifier: "")
        )
        let context = PaymentContext(session: session, hostViewController: mockPaymentResultDelegate)
        let result = await context.startApplePay()
        guard case .failure(let error) = result,
              case ApplePayProvider.ValidationError.invalidApplePayOptions = error else {
            XCTFail("Expected ApplePayProvider.ValidationError.invalidApplePayOptions but got \(String(describing: result))")
            return
        }
    }
    
    func testStartApplePayWithInvalidPaymentNetwork() async throws {
        var options = ApplePayOptions(merchantIdentifier: "merchant_id")
        options.supportedNetworks = [PKPaymentNetwork.eftpos]
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            applePayOptions: options
        )
        let context = PaymentContext(session: session, hostViewController: mockPaymentResultDelegate)
        let result = await context.startApplePay()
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
        methodType.transactionMode = TransactionMode.recurring
        
        // Session is oneoff by default
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            returnURL: "https://example.com/return"
        )
        
        // Should return false when transaction modes don't match
        XCTAssertFalse(canHandle(methodType: methodType, session: session))
    }
    
    func testCanHandleWithEmptyDisplayName() {
        // Setup method type with empty display name
        let methodType = AWXPaymentMethodType()
        methodType.name = "test_method"
        methodType.displayName = "" // Empty display name
        methodType.transactionMode = TransactionMode.oneOff
        
        // Create matching session
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            returnURL: "https://example.com/return"
        )
        
        // Should return false when display name is empty
        XCTAssertFalse(canHandle(methodType: methodType, session: session))
    }
    
    func testCanHandleWithEmptyMethodName() {
        // Setup method type with empty method name
        let methodType = AWXPaymentMethodType()
        methodType.name = "" // Empty method name
        methodType.displayName = "Test Method"
        methodType.transactionMode = TransactionMode.oneOff
        
        // Create matching session
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            returnURL: "https://example.com/return"
        )
        
        // Should return false when method name is empty
        XCTAssertFalse(canHandle(methodType: methodType, session: session))
    }
    
    func testCanHandleWithCardPayment() {
        // Setup card payment method
        let methodType = AWXPaymentMethodType()
        methodType.name = PaymentMethodKeys.card
        methodType.displayName = "Card"
        methodType.transactionMode = TransactionMode.oneOff
        methodType.cardSchemes = AWXCardScheme.allAvailable
        
        // Create matching session
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            returnURL: "https://example.com/return"
        )
        
        // Should return true for valid card payment method
        XCTAssertTrue(canHandle(methodType: methodType, session: session))
        
        // Remove card schemes to make it invalid
        methodType.cardSchemes = []
        XCTAssertFalse(canHandle(methodType: methodType, session: session))
    }
    
    func testCanHandleWithApplePay() {
        // Setup Apple Pay method
        let methodType = AWXPaymentMethodType()
        methodType.name = PaymentMethodKeys.applePay
        methodType.displayName = "Apple Pay"
        methodType.transactionMode = TransactionMode.oneOff
        
        // Create matching session with Apple Pay options
        var options = ApplePayOptions(merchantIdentifier: "merchant_id")
        options.supportedNetworks = [.visa, .masterCard]
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            applePayOptions: options,
            returnURL: "https://example.com/return"
        )

        XCTAssertTrue(canHandle(methodType: methodType, session: session))

        let sessionWithoutOptions = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            returnURL: "https://example.com/return"
        )
        XCTAssertFalse(canHandle(methodType: methodType, session: sessionWithoutOptions))
    }
    
    func testCanHandleWithWeChatPay() {
        // Setup WeChat Pay method
        let methodType = AWXPaymentMethodType()
        methodType.name = PaymentMethodKeys.wechatPay
        methodType.displayName = "WeChat Pay"
        methodType.transactionMode = TransactionMode.oneOff
        methodType.resources = AWXResources()
        methodType.resources.hasSchema = true
        
        // Create matching session
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            returnURL: "https://example.com/return"
        )

        // AirwallexPaymentTests does not link AirwallexWeChatPay.
        XCTAssertFalse(canHandle(methodType: methodType, session: session))
    }
    
    func testCanHandleWithDefaultProvider() {
        // Setup a generic payment method that would use the default provider
        let methodType = AWXPaymentMethodType()
        methodType.name = "some_other_method"
        methodType.displayName = "Other Payment Method"
        methodType.transactionMode = TransactionMode.oneOff
        methodType.resources = AWXResources()
        methodType.resources.hasSchema = true
        
        // Create matching session
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            returnURL: "https://example.com/return"
        )
        
        XCTAssertTrue(canHandle(methodType: methodType, session: session))
        methodType.resources.hasSchema = false
        XCTAssertFalse(canHandle(methodType: methodType, session: session))
    }
    
    // MARK: - Apple Pay Happy Path Test
    
    func testApplePayHappyPath() async throws {
        var options = ApplePayOptions(merchantIdentifier: "merchant.id")
        options.supportedNetworks = [.visa, .masterCard]
        mockSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            applePayOptions: options
        )
        context = PaymentContext(session: mockSession, hostViewController: mockPaymentResultDelegate)
        
        // Create mock provider factory with a success-returning MockApplePayProvider
        let mockFactory = MockProviderFactory()
        let mockApplePayProvider = MockApplePayProvider(session: mockSession,
            shouldSucceed: true)
        mockFactory.mockApplePayProvider = mockApplePayProvider
        
        // Inject mock factory into the payment context
        context.providerFactory = mockFactory
        
        // Start Apple Pay payment
        let result = await context.startApplePay()
        XCTAssertTrue(result.isSuccess)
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
        
        let billing = ContactInfo(
            firstName: "John",
            lastName: "Doe",
            address: Address(
                countryCode: mockAddress.countryCode,
                state: mockAddress.state,
                city: mockAddress.city,
                street: mockAddress.street,
                postcode: mockAddress.postcode
            )
        )
        
        // Create mock provider factory with a success-returning MockCardProvider
        let mockFactory = MockProviderFactory()
        let mockCardProvider = MockCardProvider(
            session: mockSession,
            shouldSucceed: true
        )
        mockFactory.mockCardProvider = mockCardProvider
        
        // Inject mock factory into the payment context
        context.providerFactory = mockFactory
        
        let result = await context.startCardPayment(with: card, billing: billing)
        XCTAssertTrue(result.isSuccess)
        XCTAssertNil(result.error)
        XCTAssertNil(mockPaymentResultDelegate.result)
        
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
        
        // Inject mock factory into the payment context
        context.providerFactory = mockFactory
        
        let result = await context.startConsentPayment(with: consent)
        XCTAssertTrue(result.isSuccess)
        XCTAssertNil(result.error)
        XCTAssertNil(mockPaymentResultDelegate.result)
        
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
        
        // Inject mock factory into the payment context
        context.providerFactory = mockFactory
        
        let result = await context.startConsentPayment(withId: consent.id)
        XCTAssertTrue(result.isSuccess)
        XCTAssertNil(result.error)
        XCTAssertNil(mockPaymentResultDelegate.result)
        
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

        // Inject mock factory into the payment context
        context.providerFactory = mockFactory

        let result = await context.startRedirectPayment(with: "wechatpay", additionalInfo: ["key": "value"])

        XCTAssertTrue(result.isSuccess)
        XCTAssertNil(result.error)
        XCTAssertNil(mockPaymentResultDelegate.result)

        // Verify the mock provider was used
        XCTAssertTrue(mockFactory.redirectProviderCalled)
        XCTAssertTrue(mockRedirectProvider.startPaymentCalled)
        XCTAssertEqual(mockRedirectProvider.lastPaymentMethodUsed, "wechatpay")
        XCTAssertEqual(mockRedirectProvider.lastAdditionalInfoUsed, ["key": "value"])
    }

    func testRedirectPaymentRecurringUsesRedirectProviderOnly() async throws {
        mockPaymentIntent.customerId = mockCustomerId
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .merchant),
            returnURL: "https://example.com"
        )
        let context = PaymentContext(session: session, hostViewController: mockPaymentResultDelegate)
        let mockFactory = MockProviderFactory()
        let mockRedirectProvider = MockRedirectProvider(
            session: session,
            shouldSucceed: true
        )
        mockFactory.mockRedirectProvider = mockRedirectProvider
        context.providerFactory = mockFactory

        let result = await context.startRedirectPayment(with: "paypal", additionalInfo: nil)

        XCTAssertTrue(result.isSuccess)
        XCTAssertTrue(mockFactory.redirectProviderCalled)
        XCTAssertFalse(mockFactory.cardProviderCalled)
        XCTAssertFalse(mockFactory.applePayProviderCalled)
        XCTAssertTrue(mockRedirectProvider.startPaymentCalled)
        XCTAssertEqual(mockRedirectProvider.lastPaymentMethodUsed, "paypal")
    }

    func testCheckoutConfirmLoadsSessionOnce() async {
        let apiClient = MockAPIClient()
        let response = CheckoutSessionResponse(
            sellerId: "seller",
            uiMode: "HOSTED",
            mode: .payment,
            status: .requested,
            expiresAt: "2026-10-26T00:00:00Z",
            configuration: .init(),
            dataCollection: .init(),
            amount: Decimal(string: "10"),
            currency: "AUD",
            ipCountryCode: "AU",
            clientSecret: "pa-secret",
            customerId: "cus_1"
        )
        apiClient.checkoutSessionRequest.handler = { _ in response }
        apiClient.confirmCheckoutSession.handler = { _ in
            ConfirmCheckoutResponse(
                amount: 10,
                currency: "AUD",
                status: .completed,
                paymentStatus: .paid
            )
        }
        let session = Session(checkoutToken: "checkout-token")
        let context = PaymentContext(
            session: session,
            hostViewController: mockPaymentResultDelegate,
            apiClient: apiClient
        )
        let card = AWXCard()
        card.number = "4242424242424242"
        card.expiryMonth = "12"
        card.expiryYear = "2030"
        card.cvc = "123"

        let first = await context.startCardPayment(with: card, billing: nil)
        XCTAssertTrue(first.isSuccess, first.error?.localizedDescription ?? "")
        XCTAssertEqual(apiClient.checkoutSessionRequest.requests.count, 1)
        XCTAssertEqual(apiClient.confirmCheckoutSession.requests.count, 1)

        let second = await context.startCardPayment(with: card, billing: nil)
        XCTAssertTrue(second.isSuccess, second.error?.localizedDescription ?? "")
        XCTAssertEqual(apiClient.checkoutSessionRequest.requests.count, 1)
        XCTAssertEqual(apiClient.confirmCheckoutSession.requests.count, 2)
    }
}
