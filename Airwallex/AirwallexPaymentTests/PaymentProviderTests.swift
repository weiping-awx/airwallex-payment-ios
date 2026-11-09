//
//  PaymentProviderTests.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 28/8/25.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
#if canImport(AirwallexCoreSwift)
import AirwallexCoreSwift
#endif
@testable import AirwallexPayment
import XCTest

class PaymentProviderTests: XCTestCase {
    
    // MARK: - Test Properties
    
    private var mockSession: Session!
    private var mockPaymentIntent: AWXPaymentIntent!
    
    // MARK: - Setup and Teardown
    
    override func setUp() {
        super.setUp()
        
        // Create mock payment intent
        mockPaymentIntent = AWXPaymentIntent()
        mockPaymentIntent.id = "test_intent_id"
        mockPaymentIntent.clientSecret = "test_client_secret"
        mockPaymentIntent.amount = NSDecimalNumber(string: "10.00")
        mockPaymentIntent.currency = "USD"
        mockPaymentIntent.customerId = "test_customer_id"
        
        // Create mock session
        mockSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            returnURL: "https://example.com"
        )
    }

    override func tearDown() {
        mockSession = nil
        mockPaymentIntent = nil
        super.tearDown()
    }
    
    // MARK: - Initialization Tests
    
    func testInitWithValidParameters() throws {
        // Test initialization with valid parameters
        let context = try PaymentContext(session: mockSession, hostViewController: nil)
        let provider = PaymentProviderStub(context: context)

        // Verify properties are correctly initialized
        XCTAssertTrue(provider.session === mockSession)
        XCTAssertTrue(provider.apiClient === context.apiClient)
    }
    
    // MARK: - Helper Method Tests
    
    func testCreatePaymentMethodOptionsForCard() throws {
        // Create a provider
        let provider = PaymentProviderStub(
            context: try PaymentContext(session: mockSession, hostViewController: nil)
        )
        
        // Create a card payment method
        let cardMethod = AWXPaymentMethod()
        cardMethod.type = PaymentMethodKeys.card
        
        // Test creating options for card payment
        let options = provider.createPaymentMethodOptions(cardMethod)
        
        // Verify options are correctly created
        XCTAssertNotNil(options)
        XCTAssertNotNil(options?.card)
        XCTAssertEqual(options?.card?.autoCapture, mockSession.autoCapture)
    }
    
    func testCreatePaymentMethodOptionsForApplePay() throws {
        // Create a provider
        let provider = PaymentProviderStub(
            context: try PaymentContext(session: mockSession, hostViewController: nil)
        )
        
        // Create an Apple Pay payment method
        let applePayMethod = AWXPaymentMethod()
        applePayMethod.type = PaymentMethodKeys.applePay
        
        // Test creating options for Apple Pay
        let options = provider.createPaymentMethodOptions(applePayMethod)
        
        // Verify options are correctly created
        XCTAssertNotNil(options)
        XCTAssertNotNil(options?.card)
        XCTAssertEqual(options?.card?.autoCapture, mockSession.autoCapture)
    }
    
    func testCreatePaymentMethodOptionsForUnsupportedMethod() throws {
        // Create a provider
        let provider = PaymentProviderStub(
            context: try PaymentContext(session: mockSession, hostViewController: nil)
        )
        
        // Create an unsupported payment method
        let unsupportedMethod = AWXPaymentMethod()
        unsupportedMethod.type = "unsupported_method"
        
        // Test creating options for unsupported method
        let options = provider.createPaymentMethodOptions(unsupportedMethod)
        
        // Verify no options are created for unsupported methods
        XCTAssertNil(options)
    }
    
    func testCreateConfirmIntentRequestWithMethod() async throws {
        // Create a provider
        let provider = PaymentProviderStub(
            context: try PaymentContext(session: mockSession, hostViewController: nil)
        )
        
        // Create a payment method
        let method = AWXPaymentMethod()
        method.type = PaymentMethodKeys.card
        
        // Test creating confirm intent request with method
        let request = try await provider.createConfirmIntentRequest(method: method, consent: nil, consentOptions: nil)
        
        // Verify request is correctly configured
        XCTAssertEqual(request.paymentIntentId, mockPaymentIntent.id)
        XCTAssertEqual(request.customerId, mockPaymentIntent.customerId)
        XCTAssertEqual(request.paymentMethod, PaymentMethod(method))
        XCTAssertNil(request.paymentConsent)
        XCTAssertNotNil(request.device)
        XCTAssertEqual(request.returnURL, URLStrings.threeDSReturnURL)
        XCTAssertNotNil(request.options)
        XCTAssertNil(request.consentOptions)
    }
    
    func testCreateConfirmIntentRequestWithConsent() async throws {
        // Create a provider
        let provider = PaymentProviderStub(
            context: try PaymentContext(session: mockSession, hostViewController: nil)
        )
        
        let method = AWXPaymentMethod()
        method.type = PaymentMethodKeys.card
        let consent = AWXPaymentConsent()
        consent.id = "test_consent_id"
        
        let request = try await provider.createConfirmIntentRequest(method: method, consent: consent, consentOptions: nil)
        
        XCTAssertEqual(request.paymentIntentId, mockPaymentIntent.id)
        XCTAssertEqual(request.customerId, mockPaymentIntent.customerId)
        XCTAssertEqual(request.paymentMethod, PaymentMethod(method))
        XCTAssertEqual(request.paymentConsent, PaymentConsent(consent))
        XCTAssertNotNil(request.device)
        XCTAssertEqual(request.returnURL, URLStrings.threeDSReturnURL)
        XCTAssertNotNil(request.options)
        XCTAssertNil(request.consentOptions)
    }
    
    func testCreateConfirmIntentRequestWithConsentOptions() async throws {
        // Create a provider
        let provider = PaymentProviderStub(
            context: try PaymentContext(session: mockSession, hostViewController: nil)
        )
        
        let method = AWXPaymentMethod()
        method.type = PaymentMethodKeys.card
        let consent = AWXPaymentConsent()
        consent.id = "test_consent_id"
        
        let request = try await provider.createConfirmIntentRequest(
            method: method,
            consent: consent,
            consentOptions: PaymentConsentOptions(
                nextTriggeredBy: .merchant,
                merchantTriggerReason: .installments
            )
        )
        
        // Verify request is correctly configured
        XCTAssertNotNil(request.consentOptions)
        XCTAssertEqual(request.consentOptions?.nextTriggeredBy, .merchant)
        XCTAssertEqual(request.consentOptions?.merchantTriggerReason, .installments)
    }

    func testCreateConfirmIntentRequestForLPMForcesMerchantTrigger() async throws {
        let provider = PaymentProviderStub(
            context: try PaymentContext(session: mockSession, hostViewController: nil)
        )

        let method = AWXPaymentMethod()
        method.type = "paypal"

        let request = try await provider.createConfirmIntentRequest(
            method: method,
            consent: nil,
            consentOptions: PaymentConsentOptions(nextTriggeredBy: .customer)
        )

        XCTAssertEqual(request.consentOptions?.nextTriggeredBy, .merchant)
        XCTAssertEqual(request.consentOptions?.merchantTriggerReason, .undefined)
    }

    func testCreateConfirmIntentRequestForLPMPreservesMerchantTriggerReason() async throws {
        let provider = PaymentProviderStub(
            context: try PaymentContext(session: mockSession, hostViewController: nil)
        )

        let method = AWXPaymentMethod()
        method.type = "paypal"

        let request = try await provider.createConfirmIntentRequest(
            method: method,
            consent: nil,
            consentOptions: PaymentConsentOptions(
                nextTriggeredBy: .merchant,
                merchantTriggerReason: .scheduled
            )
        )

        XCTAssertEqual(request.consentOptions?.nextTriggeredBy, .merchant)
        XCTAssertEqual(request.consentOptions?.merchantTriggerReason, .scheduled)
    }

    func testCreateConfirmIntentRequestForApplePayKeepsCustomerTrigger() async throws {
        let provider = PaymentProviderStub(
            context: try PaymentContext(session: mockSession, hostViewController: nil)
        )

        let method = AWXPaymentMethod()
        method.type = PaymentMethodKeys.applePay

        let request = try await provider.createConfirmIntentRequest(
            method: method,
            consent: nil,
            consentOptions: PaymentConsentOptions(nextTriggeredBy: .customer)
        )

        XCTAssertEqual(request.consentOptions?.nextTriggeredBy, .customer)
    }

    func testCreateConfirmIntentRequestForLPMUsesSessionReturnURL() async throws {
        let provider = PaymentProviderStub(
            context: try PaymentContext(session: mockSession, hostViewController: nil)
        )

        let method = AWXPaymentMethod()
        method.type = "paypal"

        let request = try await provider.createConfirmIntentRequest(method: method, consent: nil, consentOptions: nil)

        XCTAssertEqual(request.returnURL, mockSession.returnURL)
        XCTAssertNil(request.options)
        XCTAssertEqual(request.paymentMethod, PaymentMethod(method))
    }

    func testCreateConfirmIntentRequestForCheckoutSessionWithCard() async throws {
        let checkoutSession = Session(checkoutToken: "checkout-token")
        checkoutSession.apply(
            CheckoutSessionResponse(
                sellerId: "seller",
                uiMode: "HOSTED",
                mode: .payment,
                status: .requested,
                expiresAt: "2026-10-26T00:00:00Z",
                configuration: .init(paymentMethodOptions: .init(autoCapture: false)),
                dataCollection: .init(),
                amount: Decimal(string: "25.00"),
                currency: "USD",
                customerId: "cus_checkout",
                returnURL: URL(string: "https://example.com/return")
            )
        )
        let provider = PaymentProviderStub(
            context: try PaymentContext(session: checkoutSession, hostViewController: nil, apiClient: nil)
        )

        let method = AWXPaymentMethod()
        method.type = PaymentMethodKeys.card
        let consent = AWXPaymentConsent()
        consent.id = "cst_checkout"

        let request = try await provider.createConfirmIntentRequest(
            method: method,
            consent: consent,
            consentOptions: PaymentConsentOptions(nextTriggeredBy: .customer)
        )

        XCTAssertNil(request.paymentIntentId)
        XCTAssertEqual(request.customerId, "cus_checkout")
        XCTAssertEqual(request.paymentMethod, PaymentMethod(method))
        XCTAssertEqual(request.paymentConsent, PaymentConsent(consent))
        XCTAssertNotNil(request.device)
        XCTAssertEqual(request.returnURL, URLStrings.threeDSReturnURL)
        XCTAssertEqual(request.options?.card?.autoCapture, false)
        XCTAssertEqual(request.consentOptions?.nextTriggeredBy, .customer)
    }

    func testCreateConfirmIntentRequestForCheckoutSessionLPMForcesMerchantTriggerAndUsesSessionReturnURL() async throws {
        let checkoutSession = Session(checkoutToken: "checkout-token")
        checkoutSession.apply(
            CheckoutSessionResponse(
                sellerId: "seller",
                uiMode: "HOSTED",
                mode: .subscription,
                status: .requested,
                expiresAt: "2026-10-26T00:00:00Z",
                configuration: .init(),
                dataCollection: .init(),
                amount: Decimal(string: "25.00"),
                currency: "USD",
                customerId: "cus_checkout",
                returnURL: URL(string: "https://example.com/checkout-return")
            )
        )
        let provider = PaymentProviderStub(
            context: try PaymentContext(session: checkoutSession, hostViewController: nil, apiClient: nil)
        )

        let method = AWXPaymentMethod()
        method.type = "paypal"

        let request = try await provider.createConfirmIntentRequest(
            method: method,
            consent: nil,
            consentOptions: PaymentConsentOptions(nextTriggeredBy: .customer)
        )

        XCTAssertNil(request.paymentIntentId)
        XCTAssertEqual(request.returnURL, "https://example.com/checkout-return")
        XCTAssertNil(request.options)
        XCTAssertEqual(request.consentOptions?.nextTriggeredBy, .merchant)
    }

    func testHandlePaymentResponseSuccessReturnsConsentId() async throws {
        let provider = try makeProvider()
        let response = try confirmResponse([
            "status": "SUCCEEDED",
            "payment_consent_id": "cst_from_confirm"
        ])

        let result = await provider.handlePaymentResponse(response, error: nil)

        XCTAssertTrue(result.isSuccess)
        XCTAssertEqual(result.consentId, "cst_from_confirm")
        XCTAssertNil(result.error)
    }

    func testHandlePaymentResponseSuccessWithoutConsentId() async throws {
        let provider = try makeProvider()
        let response = try confirmResponse([
            "status": "SUCCEEDED"
        ])

        let result = await provider.handlePaymentResponse(response, error: nil)

        XCTAssertTrue(result.isSuccess)
        XCTAssertNil(result.consentId)
        XCTAssertNil(result.error)
    }

    func testHandlePaymentResponseUnknownNextActionFailsWithoutConsent() async throws {
        let provider = try makeProvider()
        let response = try confirmResponse([
            "status": "REQUIRES_CUSTOMER_ACTION",
            "payment_consent_id": "cst_ignored",
            "next_action": ["type": "not_a_real_type"]
        ])

        let result = await provider.handlePaymentResponse(response, error: nil)

        XCTAssertTrue(result.isFailure)
        XCTAssertEqual(result.error?.localizedDescription, "Unknown next action type.")
        XCTAssertNil(result.consentId)
    }

    func testHandlePaymentResponseCallSDKWithoutWeChatFails() async throws {
        let provider = try makeProvider()
        let response = try confirmResponse([
            "status": "REQUIRES_CUSTOMER_ACTION",
            "payment_consent_id": "cst_ignored",
            "next_action": ["type": "call_sdk"]
        ])

        let result = await provider.handlePaymentResponse(response, error: nil)

        XCTAssertTrue(result.isFailure)
        XCTAssertEqual(result.error?.localizedDescription, "Unknown next action type.")
        XCTAssertNil(result.consentId)
    }

    func testHandlePaymentResponseRedirectWithoutURLFails() async throws {
        let provider = try makeProvider()
        let response = try confirmResponse([
            "status": "REQUIRES_CUSTOMER_ACTION",
            "next_action": ["type": "redirect"]
        ])

        let result = await provider.handlePaymentResponse(response, error: nil)

        XCTAssertTrue(result.isFailure)
        XCTAssertEqual(result.error?.localizedDescription, "Missing redirect URL.")
        XCTAssertNil(result.consentId)
    }

    func testHandlePaymentResponseWithErrorDoesNotStartNextAction() async throws {
        let provider = try makeProvider()
        let error = NSError(domain: AWXSDKErrorDomain, code: -1, userInfo: [
            NSLocalizedDescriptionKey: "network failed"
        ])
        let response = try confirmResponse([
            "status": "REQUIRES_CUSTOMER_ACTION",
            "next_action": ["type": "redirect", "url": "https://example.com"]
        ])

        let result = await provider.handlePaymentResponse(response, error: error)

        XCTAssertTrue(result.isFailure)
        XCTAssertEqual(result.error?.localizedDescription, "network failed")
        XCTAssertNil(result.consentId)
    }

    // MARK: - Helpers

    private func makeProvider() throws -> PaymentProviderStub {
        PaymentProviderStub(
            context: try PaymentContext(session: mockSession, hostViewController: nil)
        )
    }

    private func confirmResponse(_ json: [String: Any]) throws -> AWXConfirmPaymentIntentResponse {
        let data = try JSONSerialization.data(withJSONObject: json)
        return AWXConfirmPaymentIntentResponse.parse(data) as! AWXConfirmPaymentIntentResponse
    }
}

private final class PaymentProviderStub: PaymentProvider {
    let context: PaymentContext

    init(context: PaymentContext) {
        self.context = context
    }
}
