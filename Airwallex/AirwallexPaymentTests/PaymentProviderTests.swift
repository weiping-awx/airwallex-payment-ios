//
//  PaymentProviderTests.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 28/8/25.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
import UIKit
import XCTest

class PaymentProviderTests: XCTestCase {
    
    // MARK: - Test Properties
    
    private var mockDelegate: MockProviderDelegate!
    private var mockSession: Session!
    private var mockPaymentIntent: AWXPaymentIntent!
    private var mockApiClient: AWXAPIClient!
    private var mockMethodType: AWXPaymentMethodType!
    
    // MARK: - Setup and Teardown
    
    override func setUp() {
        super.setUp()
        
        // Set up mock URL protocol for network testing
        MockURLProtocol.resetMockResponses()
        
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
        
        // Create mock payment method type
        mockMethodType = AWXPaymentMethodType()
        mockMethodType.name = AWXCardKey
        
        // Create mock provider delegate
        mockDelegate = MockProviderDelegate()
        
        // Create mock API client with MockURLProtocol
        let sessionConfiguration = URLSessionConfiguration.ephemeral
        sessionConfiguration.protocolClasses = [MockURLProtocol.self]
        let clientConfiguration = AWXAPIClientConfiguration()
        clientConfiguration.sessionConfiguration = sessionConfiguration
        mockApiClient = AWXAPIClient(configuration: clientConfiguration)
    }
    
    override func tearDown() {
        mockDelegate = nil
        mockSession = nil
        mockPaymentIntent = nil
        mockApiClient = nil
        mockMethodType = nil
        MockURLProtocol.resetMockResponses()
        super.tearDown()
    }
    
    // MARK: - Initialization Tests
    
    func testInitWithValidParameters() {
        // Test initialization with valid parameters
        let provider = PaymentProvider(
            delegate: mockDelegate,
            session: mockSession,
            methodType: mockMethodType,
            apiClient: mockApiClient
        )
        
        // Verify properties are correctly initialized
        XCTAssertTrue(provider.delegate === mockDelegate)
        XCTAssertTrue(provider.session === mockSession)
        XCTAssertEqual(provider.paymentMethodType, mockMethodType)
        XCTAssertTrue(provider.apiClient === mockApiClient)
    }
    
    // MARK: - Helper Method Tests
    
    func testCreatePaymentMethodOptionsForCard() {
        // Create a provider
        let provider = PaymentProvider(
            delegate: mockDelegate,
            session: mockSession,
            methodType: mockMethodType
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
        let provider = PaymentProvider(
            delegate: mockDelegate,
            session: mockSession,
            methodType: mockMethodType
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
        let provider = PaymentProvider(
            delegate: mockDelegate,
            session: mockSession,
            methodType: mockMethodType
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
        let provider = PaymentProvider(
            delegate: mockDelegate,
            session: mockSession,
            methodType: mockMethodType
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
        let provider = PaymentProvider(
            delegate: mockDelegate,
            session: mockSession,
            methodType: mockMethodType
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
        let provider = PaymentProvider(
            delegate: mockDelegate,
            session: mockSession,
            methodType: mockMethodType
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

    func testCreateConfirmIntentRequestForLPMUsesSessionReturnURL() async throws {
        let provider = PaymentProvider(
            delegate: mockDelegate,
            session: mockSession,
            methodType: mockMethodType
        )

        let method = AWXPaymentMethod()
        method.type = "paypal"

        let request = try await provider.createConfirmIntentRequest(method: method, consent: nil, consentOptions: nil)

        XCTAssertEqual(request.returnURL, mockSession.returnURL)
        XCTAssertNil(request.options)
        XCTAssertEqual(request.paymentMethod, method)
    }

    func testCreateConsentStoresConsent() async throws {
        let provider = PaymentProvider(
            delegate: mockDelegate,
            session: mockSession,
            methodType: mockMethodType,
            apiClient: mockApiClient
        )
        MockURLProtocol.mockSuccess(
            data: try JSONSerialization.data(withJSONObject: [
                "id": "cst_create",
                "customer_id": "test_customer_id",
                "status": "PENDING"
            ])
        )

        let request = AWXCreatePaymentConsentRequest()
        request.customerId = "test_customer_id"
        request.nextTriggerByType = .merchantType
        request.merchantTriggerReason = .unscheduled

        let response = try await provider.createConsent(request)

        XCTAssertEqual(response.consent.id, "cst_create")
        XCTAssertEqual(provider.paymentConsent?.id, "cst_create")
        await MainActor.run {
            XCTAssertEqual(mockDelegate.didStartRequest, 1)
            XCTAssertEqual(mockDelegate.didEndRequest, 1)
        }

        XCTAssertEqual(MockURLProtocol.lastRequest?.url?.path, "/api/v1/pa/payment_consents/create")
    }

    func testVerifyConsentReportsIntentIdAndSuccess() async throws {
        let provider = PaymentProvider(
            delegate: mockDelegate,
            session: mockSession,
            methodType: mockMethodType,
            apiClient: mockApiClient
        )
        MockURLProtocol.mockSuccess(
            data: try JSONSerialization.data(withJSONObject: [
                "id": "cst_verify",
                "status": "VERIFIED",
                "initial_payment_intent_id": "int_from_verify"
            ])
        )

        let consent = AWXPaymentConsent()
        consent.id = "cst_verify"
        let method = AWXPaymentMethod()
        method.type = "paypal"
        method.additionalParams = ["flow": "mobile_app", "os_type": "ios"]

        let request = AWXVerifyPaymentConsentRequest()
        request.paymentMethod = method
        request.consent = consent
        request.currency = "USD"
        request.returnURL = "https://example.com"
        request.device = AWXDevice.withRiskSessionId()

        await provider.verifyConsent(request)

        await MainActor.run {
            XCTAssertEqual(mockDelegate.paymentIntentId, "int_from_verify")
            XCTAssertEqual(mockDelegate.paymentConsentId, "cst_verify")
            XCTAssertEqual(mockDelegate.completionStatus, .success)
            XCTAssertNil(mockDelegate.completionError)
        }
        XCTAssertEqual(MockURLProtocol.lastRequest?.url?.path, "/api/v1/pa/payment_consents/cst_verify/verify")
    }

    func testConfirmIntentReportsPaymentConsentId() async throws {
        let provider = PaymentProvider(
            delegate: mockDelegate,
            session: mockSession,
            methodType: mockMethodType,
            apiClient: mockApiClient
        )
        MockURLProtocol.mockSuccess(
            data: try JSONSerialization.data(withJSONObject: [
                "status": "SUCCEEDED",
                "payment_consent_id": "cst_from_confirm"
            ])
        )
        let method = AWXPaymentMethod()
        method.type = AWXCardKey
        let request = try await provider.createConfirmIntentRequest(method: method, consent: nil, consentOptions: nil)
        await provider.confirmIntent(request)

        await MainActor.run {
            XCTAssertEqual(mockDelegate.completionStatus, .success)
            XCTAssertEqual(mockDelegate.paymentConsentId, "cst_from_confirm")
            XCTAssertNil(mockDelegate.completionError)
        }
    }

    func testConfirmIntentWithoutPaymentConsentId() async throws {
        let provider = PaymentProvider(
            delegate: mockDelegate,
            session: mockSession,
            methodType: mockMethodType,
            apiClient: mockApiClient
        )
        MockURLProtocol.mockSuccess(
            data: try JSONSerialization.data(withJSONObject: [
                "status": "SUCCEEDED"
            ])
        )
        let method = AWXPaymentMethod()
        method.type = AWXCardKey
        let request = try await provider.createConfirmIntentRequest(method: method, consent: nil, consentOptions: nil)
        await provider.confirmIntent(request)

        await MainActor.run {
            XCTAssertEqual(mockDelegate.completionStatus, .success)
            XCTAssertNil(mockDelegate.paymentConsentId)
        }
    }

    func testVerifyConsentFailure() async {
        let provider = PaymentProvider(
            delegate: mockDelegate,
            session: mockSession,
            methodType: mockMethodType,
            apiClient: mockApiClient
        )
        MockURLProtocol.mockFailure()

        let consent = AWXPaymentConsent()
        consent.id = "cst_verify"
        let request = AWXVerifyPaymentConsentRequest()
        request.paymentMethod = AWXPaymentMethod()
        request.consent = consent
        request.currency = "USD"

        await provider.verifyConsent(request)

        await MainActor.run {
            XCTAssertEqual(mockDelegate.completionStatus, .failure)
            XCTAssertNotNil(mockDelegate.completionError)
        }
    }

    // MARK: - Next Action Orchestration

    func testHandleRequestCompleteUnknownNextActionFailsWithoutConsent() async throws {
        let provider = makeProvider()
        let response = try confirmResponse([
            "status": "REQUIRES_CUSTOMER_ACTION",
            "payment_consent_id": "cst_ignored",
            "next_action": ["type": "not_a_real_type"]
        ])

        await MainActor.run {
            provider.handleRequestComplete(response, error: nil)
        }
        await waitUntilCompleted()

        await MainActor.run {
            XCTAssertEqual(mockDelegate.didEndRequest, 1)
            XCTAssertEqual(mockDelegate.didStartRequest, 1)
            XCTAssertEqual(mockDelegate.completionStatus, .failure)
            XCTAssertEqual(
                (mockDelegate.completionError as NSError?)?.localizedDescription,
                "Unknown next action type."
            )
            XCTAssertNil(mockDelegate.paymentConsentId)
        }
    }

    func testHandleRequestCompleteCallSDKWithoutWeChatFails() async throws {
        let provider = makeProvider()
        let response = try confirmResponse([
            "status": "REQUIRES_CUSTOMER_ACTION",
            "payment_consent_id": "cst_ignored",
            "next_action": ["type": "call_sdk"]
        ])

        await MainActor.run {
            provider.handleRequestComplete(response, error: nil)
        }
        await waitUntilCompleted()

        await MainActor.run {
            XCTAssertEqual(mockDelegate.completionStatus, .failure)
            XCTAssertEqual(
                (mockDelegate.completionError as NSError?)?.localizedDescription,
                "Unknown next action type."
            )
            XCTAssertNil(mockDelegate.paymentConsentId)
        }
    }

    func testHandleRequestCompleteRedirectWithoutURLFails() async throws {
        let provider = makeProvider()
        let response = try confirmResponse([
            "status": "REQUIRES_CUSTOMER_ACTION",
            "next_action": ["type": "redirect"]
        ])

        await MainActor.run {
            provider.handleRequestComplete(response, error: nil)
        }
        await waitUntilCompleted()

        await MainActor.run {
            XCTAssertEqual(mockDelegate.completionStatus, .failure)
            XCTAssertEqual(
                (mockDelegate.completionError as NSError?)?.localizedDescription,
                "Missing redirect URL."
            )
            XCTAssertNil(mockDelegate.paymentConsentId)
        }
    }

    func testConfirmIntentUnknownNextActionFails() async throws {
        let provider = makeProvider()
        MockURLProtocol.mockSuccess(
            data: try JSONSerialization.data(withJSONObject: [
                "status": "REQUIRES_CUSTOMER_ACTION",
                "payment_consent_id": "cst_from_confirm",
                "next_action": ["type": "unknown_action"]
            ])
        )
        let method = AWXPaymentMethod()
        method.type = AWXCardKey
        let request = try await provider.createConfirmIntentRequest(method: method, consent: nil, consentOptions: nil)
        await provider.confirmIntent(request)
        await waitUntilCompleted()

        await MainActor.run {
            XCTAssertEqual(mockDelegate.completionStatus, .failure)
            XCTAssertEqual(
                (mockDelegate.completionError as NSError?)?.localizedDescription,
                "Unknown next action type."
            )
            XCTAssertNil(mockDelegate.paymentConsentId)
        }
    }

    func testVerifyConsentUnknownNextActionFailsWithoutConsent() async throws {
        let provider = makeProvider()
        MockURLProtocol.mockSuccess(
            data: try JSONSerialization.data(withJSONObject: [
                "id": "cst_verify",
                "status": "PENDING",
                "initial_payment_intent_id": "int_from_verify",
                "next_action": ["type": "not_a_real_type"]
            ])
        )

        let consent = AWXPaymentConsent()
        consent.id = "cst_verify"
        let request = AWXVerifyPaymentConsentRequest()
        request.paymentMethod = AWXPaymentMethod()
        request.consent = consent
        request.currency = "USD"

        await provider.verifyConsent(request)
        await waitUntilCompleted()

        await MainActor.run {
            XCTAssertEqual(mockDelegate.paymentIntentId, "int_from_verify")
            XCTAssertEqual(mockDelegate.completionStatus, .failure)
            XCTAssertEqual(
                (mockDelegate.completionError as NSError?)?.localizedDescription,
                "Unknown next action type."
            )
            XCTAssertNil(mockDelegate.paymentConsentId)
        }
    }

    func testHandleRequestCompleteWithErrorDoesNotStartNextAction() {
        let provider = makeProvider()
        let error = NSError(domain: AWXSDKErrorDomain, code: -1, userInfo: [
            NSLocalizedDescriptionKey: "network failed"
        ])

        provider.handleRequestComplete(nil, error: error)

        XCTAssertEqual(mockDelegate.didEndRequest, 1)
        XCTAssertEqual(mockDelegate.didStartRequest, 0)
        XCTAssertEqual(mockDelegate.completionStatus, .failure)
        XCTAssertEqual((mockDelegate.completionError as NSError?)?.localizedDescription, "network failed")
        XCTAssertNil(mockDelegate.paymentConsentId)
    }

    // MARK: - Helpers

    private func makeProvider() -> PaymentProvider {
        PaymentProvider(
            delegate: mockDelegate,
            session: mockSession,
            methodType: mockMethodType,
            apiClient: mockApiClient
        )
    }

    private func confirmResponse(_ json: [String: Any]) throws -> AWXConfirmPaymentIntentResponse {
        let data = try JSONSerialization.data(withJSONObject: json)
        return AWXConfirmPaymentIntentResponse.parse(data) as! AWXConfirmPaymentIntentResponse
    }

    private func waitUntilCompleted(timeout: TimeInterval = 2) async {
        let deadline = Date().addingTimeInterval(timeout)
        while mockDelegate.completionStatus == nil, Date() < deadline {
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        if mockDelegate.completionStatus == nil {
            XCTFail("Timed out waiting for payment completion")
        }
    }
}
