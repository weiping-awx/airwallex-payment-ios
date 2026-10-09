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
    
    func testInitWithValidParameters() {
        // Test initialization with valid parameters
        let context = PaymentContext(session: mockSession, hostViewController: nil)
        let provider = PaymentProviderStub(context: context)

        // Verify properties are correctly initialized
        XCTAssertTrue(provider.session === mockSession)
        XCTAssertTrue(provider.apiClient === context.apiClient)
    }
    
    // MARK: - Helper Method Tests
    
    func testCreatePaymentMethodOptionsForCard() {
        // Create a provider
        let provider = PaymentProviderStub(
            context: PaymentContext(session: mockSession, hostViewController: nil)
        )
        
        // Create a card payment method
        let cardMethod = AWXPaymentMethod()
        cardMethod.type = AWXCardKey
        
        // Test creating options for card payment
        let options = provider.createPaymentMethodOptions(cardMethod)
        
        // Verify options are correctly created
        XCTAssertNotNil(options)
        XCTAssertNotNil(options?.cardOptions)
        XCTAssertEqual(options?.cardOptions?.autoCapture, mockSession.autoCapture)
    }
    
    func testCreatePaymentMethodOptionsForApplePay() {
        // Create a provider
        let provider = PaymentProviderStub(
            context: PaymentContext(session: mockSession, hostViewController: nil)
        )
        
        // Create an Apple Pay payment method
        let applePayMethod = AWXPaymentMethod()
        applePayMethod.type = AWXApplePayKey
        
        // Test creating options for Apple Pay
        let options = provider.createPaymentMethodOptions(applePayMethod)
        
        // Verify options are correctly created
        XCTAssertNotNil(options)
        XCTAssertNotNil(options?.cardOptions)
        XCTAssertEqual(options?.cardOptions?.autoCapture, mockSession.autoCapture)
        XCTAssertNil(options?.cardOptions?.threeDs) // No 3DS for Apple Pay
    }
    
    func testCreatePaymentMethodOptionsForUnsupportedMethod() {
        // Create a provider
        let provider = PaymentProviderStub(
            context: PaymentContext(session: mockSession, hostViewController: nil)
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
            context: PaymentContext(session: mockSession, hostViewController: nil)
        )
        
        // Create a payment method
        let method = AWXPaymentMethod()
        method.type = AWXCardKey
        
        // Test creating confirm intent request with method
        let request = try await provider.createConfirmIntentRequest(method: method, consent: nil, consentOptions: nil)
        
        // Verify request is correctly configured
        XCTAssertEqual(request.intentId, mockPaymentIntent.id)
        XCTAssertEqual(request.customerId, mockPaymentIntent.customerId)
        XCTAssertEqual(request.paymentMethod, method)
        XCTAssertNil(request.paymentConsent)
        XCTAssertNotNil(request.device)
        XCTAssertEqual(request.returnURL, AWXThreeDSReturnURL)
        XCTAssertNotNil(request.options)
        XCTAssertNil(request.consentOptions)
    }
    
    func testCreateConfirmIntentRequestWithConsent() async throws {
        // Create a provider
        let provider = PaymentProviderStub(
            context: PaymentContext(session: mockSession, hostViewController: nil)
        )
        
        let method = AWXPaymentMethod()
        method.type = AWXCardKey
        let consent = AWXPaymentConsent()
        consent.id = "test_consent_id"
        
        let request = try await provider.createConfirmIntentRequest(method: method, consent: consent, consentOptions: nil)
        
        XCTAssertEqual(request.intentId, mockPaymentIntent.id)
        XCTAssertEqual(request.customerId, mockPaymentIntent.customerId)
        XCTAssertEqual(request.paymentMethod, method)
        XCTAssertEqual(request.paymentConsent, consent)
        XCTAssertNotNil(request.device)
        XCTAssertEqual(request.returnURL, AWXThreeDSReturnURL)
        XCTAssertNotNil(request.options)
        XCTAssertNil(request.consentOptions)
    }
    
    func testCreateConfirmIntentRequestWithConsentOptions() async throws {
        // Create a provider
        let provider = PaymentProviderStub(
            context: PaymentContext(session: mockSession, hostViewController: nil)
        )
        
        let method = AWXPaymentMethod()
        method.type = AWXCardKey
        let consent = AWXPaymentConsent()
        consent.id = "test_consent_id"
        
        let request = try await provider.createConfirmIntentRequest(
            method: method,
            consent: consent,
            consentOptions: PaymentConsentOptions(
                nextTriggeredBy: .merchantType,
                merchantTriggerReason: .installments
            )
        )
        
        // Verify request is correctly configured
        XCTAssertNotNil(request.consentOptions)
        XCTAssertEqual(request.consentOptions?["next_triggered_by"] as? String, "merchant")
        XCTAssertEqual(request.consentOptions?["merchant_trigger_reason"] as? String, "installments")
    }

    func testCreateConfirmIntentRequestForLPMForcesMerchantTrigger() async throws {
        let provider = PaymentProviderStub(
            context: PaymentContext(session: mockSession, hostViewController: nil)
        )

        let method = AWXPaymentMethod()
        method.type = "paypal"

        let request = try await provider.createConfirmIntentRequest(
            method: method,
            consent: nil,
            consentOptions: PaymentConsentOptions(nextTriggeredBy: .customerType)
        )

        XCTAssertEqual(request.consentOptions?["next_triggered_by"] as? String, "merchant")
        XCTAssertNil(request.consentOptions?["merchant_trigger_reason"])
    }

    func testCreateConfirmIntentRequestForLPMPreservesMerchantTriggerReason() async throws {
        let provider = PaymentProviderStub(
            context: PaymentContext(session: mockSession, hostViewController: nil)
        )

        let method = AWXPaymentMethod()
        method.type = "paypal"

        let request = try await provider.createConfirmIntentRequest(
            method: method,
            consent: nil,
            consentOptions: PaymentConsentOptions(
                nextTriggeredBy: .merchantType,
                merchantTriggerReason: .scheduled
            )
        )

        XCTAssertEqual(request.consentOptions?["next_triggered_by"] as? String, "merchant")
        XCTAssertEqual(request.consentOptions?["merchant_trigger_reason"] as? String, "scheduled")
    }

    func testCreateConfirmIntentRequestForApplePayKeepsCustomerTrigger() async throws {
        let provider = PaymentProviderStub(
            context: PaymentContext(session: mockSession, hostViewController: nil)
        )

        let method = AWXPaymentMethod()
        method.type = AWXApplePayKey

        let request = try await provider.createConfirmIntentRequest(
            method: method,
            consent: nil,
            consentOptions: PaymentConsentOptions(nextTriggeredBy: .customerType)
        )

        XCTAssertEqual(request.consentOptions?["next_triggered_by"] as? String, "customer")
    }

    func testCreateConfirmIntentRequestForLPMUsesSessionReturnURL() async throws {
        let provider = PaymentProviderStub(
            context: PaymentContext(session: mockSession, hostViewController: nil)
        )

        let method = AWXPaymentMethod()
        method.type = "paypal"

        let request = try await provider.createConfirmIntentRequest(method: method, consent: nil, consentOptions: nil)

        XCTAssertEqual(request.returnURL, mockSession.returnURL)
        XCTAssertNil(request.options)
        XCTAssertEqual(request.paymentMethod, method)
    }

    func testHandlePaymentResponseSuccessReturnsConsentId() async throws {
        let provider = makeProvider()
        let response = try confirmResponse([
            "status": "SUCCEEDED",
            "payment_consent_id": "cst_from_confirm"
        ])

        let result = await provider.handlePaymentResponse(response, error: nil)

        XCTAssertEqual(result.status, .success)
        XCTAssertEqual(result.paymentConsentId, "cst_from_confirm")
        XCTAssertNil(result.error)
    }

    func testHandlePaymentResponseSuccessWithoutConsentId() async throws {
        let provider = makeProvider()
        let response = try confirmResponse([
            "status": "SUCCEEDED"
        ])

        let result = await provider.handlePaymentResponse(response, error: nil)

        XCTAssertEqual(result.status, .success)
        XCTAssertNil(result.paymentConsentId)
        XCTAssertNil(result.error)
    }

    func testHandlePaymentResponseUnknownNextActionFailsWithoutConsent() async throws {
        let provider = makeProvider()
        let response = try confirmResponse([
            "status": "REQUIRES_CUSTOMER_ACTION",
            "payment_consent_id": "cst_ignored",
            "next_action": ["type": "not_a_real_type"]
        ])

        let result = await provider.handlePaymentResponse(response, error: nil)

        XCTAssertEqual(result.status, .failure)
        XCTAssertEqual(result.error?.localizedDescription, "Unknown next action type.")
        XCTAssertNil(result.paymentConsentId)
    }

    func testHandlePaymentResponseCallSDKWithoutWeChatFails() async throws {
        let provider = makeProvider()
        let response = try confirmResponse([
            "status": "REQUIRES_CUSTOMER_ACTION",
            "payment_consent_id": "cst_ignored",
            "next_action": ["type": "call_sdk"]
        ])

        let result = await provider.handlePaymentResponse(response, error: nil)

        XCTAssertEqual(result.status, .failure)
        XCTAssertEqual(result.error?.localizedDescription, "Unknown next action type.")
        XCTAssertNil(result.paymentConsentId)
    }

    func testHandlePaymentResponseRedirectWithoutURLFails() async throws {
        let provider = makeProvider()
        let response = try confirmResponse([
            "status": "REQUIRES_CUSTOMER_ACTION",
            "next_action": ["type": "redirect"]
        ])

        let result = await provider.handlePaymentResponse(response, error: nil)

        XCTAssertEqual(result.status, .failure)
        XCTAssertEqual(result.error?.localizedDescription, "Missing redirect URL.")
        XCTAssertNil(result.paymentConsentId)
    }

    func testHandlePaymentResponseWithErrorDoesNotStartNextAction() async throws {
        let provider = makeProvider()
        let error = NSError(domain: AWXSDKErrorDomain, code: -1, userInfo: [
            NSLocalizedDescriptionKey: "network failed"
        ])
        let response = try confirmResponse([
            "status": "REQUIRES_CUSTOMER_ACTION",
            "next_action": ["type": "redirect", "url": "https://example.com"]
        ])

        let result = await provider.handlePaymentResponse(response, error: error)

        XCTAssertEqual(result.status, .failure)
        XCTAssertEqual(result.error?.localizedDescription, "network failed")
        XCTAssertNil(result.paymentConsentId)
    }

    // MARK: - Helpers

    private func makeProvider() -> PaymentProviderStub {
        PaymentProviderStub(
            context: PaymentContext(session: mockSession, hostViewController: nil)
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
