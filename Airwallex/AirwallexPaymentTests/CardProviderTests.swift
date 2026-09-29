//
//  CardProviderTests.swift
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
import UIKit
import XCTest

class CardProviderTests: XCTestCase {
    
    private var mockPaymentIntent: AWXPaymentIntent!
    private var mockSession: Session!
    private var mockDelegate: MockProviderDelegate!
    private var mockMethodType: AWXPaymentMethodType!
    private var apiClient: MockAPIClient!
    
    override func setUp() {
        super.setUp()
        
        apiClient = MockAPIClient()
        
        // Create mock payment intent
        let paymentIntent = AWXPaymentIntent()
        paymentIntent.id = "test_intent_id"
        paymentIntent.amount = NSDecimalNumber(string: "10.00")
        paymentIntent.currency = "USD"
        paymentIntent.clientSecret = "mock_client_secret"
        mockPaymentIntent = paymentIntent
        
        // Create mock session
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            returnURL: "https://example.com"
        )
        session.requiredBillingContactFields = []
        mockSession = session
        
        // Create mock delegate
        mockDelegate = MockProviderDelegate()
        
        // Create mock payment method type
        let methodType = AWXPaymentMethodType()
        methodType.name = AWXCardKey
        
        // Create card schemes
        let visaScheme = AWXCardScheme()
        visaScheme.name = "visa"
        let mastercardScheme = AWXCardScheme()
        mastercardScheme.name = "mastercard"
        methodType.cardSchemes = [visaScheme, mastercardScheme]
        
        mockMethodType = methodType
    }
    
    override func tearDown() {
        // Clean up after each test
        super.tearDown()
        mockPaymentIntent = nil
        mockSession = nil
        mockDelegate = nil
        apiClient = nil
    }

    private func makeProvider(session: Session? = nil, host: UIViewController? = nil) -> CardProvider {
        let resolvedSession = session ?? mockSession!
        return CardProvider(
            context: PaymentContext(
                session: resolvedSession,
                hostViewController: host,
                apiClient: apiClient
            )
        )
    }
    
    // MARK: - canHandle Tests
    
    func testCanHandleWithValidSession() {
        // Test with valid session and payment method type
        XCTAssertTrue(CardProvider.canHandle(mockSession, paymentMethod: mockMethodType))
    }
    
    func testCanHandleWithInvalidPaymentMethod() {
        // Test with invalid payment method
        let methodType = AWXPaymentMethodType()
        methodType.name = AWXApplePayKey // Not a card method
        
        XCTAssertFalse(CardProvider.canHandle(mockSession, paymentMethod: methodType))
    }
    
    // MARK: - confirmIntentWithCard Tests
    
    func testConfirmIntentWithCard() async {
        // Configure a CardProvider
        let provider = makeProvider()
        
        // Configure mock URL protocol to return success
        apiClient.confirmPaymentIntent.handler = { _ in AWXConfirmPaymentIntentResponse() }
        
        // Create test card and billing info
        let card = AWXCard()
        card.number = "4242424242424242"
        card.expiryMonth = "12"
        card.expiryYear = "2030"
        card.cvc = "123"
        
        let billing = AWXPlaceDetails()
        billing.firstName = "Test"
        billing.lastName = "User"
        
        // Call the method under test
        let result = await provider.confirmIntentWithCard(card, billing: billing, saveCard: false)
        
        // Verify the API client was called correctly
        XCTAssertEqual(result.status, .success)
        XCTAssertNil(result.error)
    }
    
    func testConfirmIntentWithCardAndSave() async {
        // Configure a CardProvider
        // Set customer ID for card saving
        mockPaymentIntent.customerId = "customer_123"
        
        let provider = makeProvider()
        
        // Configure mock URL protocol to return success
        apiClient.confirmPaymentIntent.handler = { _ in AWXConfirmPaymentIntentResponse() }
        
        // Create test card
        let card = AWXCard()
        card.number = "4242424242424242"
        card.expiryMonth = "12"
        card.expiryYear = "2030"
        card.cvc = "123"
        
        // Call the method under test with saveCard = true
        let result = await provider.confirmIntentWithCard(card, saveCard: true)
        
        // Verify the API client was called correctly
        XCTAssertEqual(result.status, .success)
        XCTAssertNil(result.error)
    }
    
    func testConfirmIntentWithCardFailure() async {
        // Configure a CardProvider
        let provider = makeProvider()
        
        // Configure mock URL protocol to return failure
        // Leave the default handler, which throws.
        
        // Create test card
        let card = AWXCard()
        card.number = "4242424242424242"
        card.expiryMonth = "12"
        card.expiryYear = "2030"
        card.cvc = "123"
        
        // Call the method under test
        let result = await provider.confirmIntentWithCard(card, saveCard: false)
        
        // Verify the API client was called correctly
        guard case .failure = result else {
            XCTFail("Expected failure, got \(result)")
            return
        }
    }
    
    func testConfirmIntentWithCardThrowsErrorInCreateRequest() async {
        
        let intentProvider = MockPaymentIntentProviderWithError()
        let session = Session(
            paymentIntentProvider: intentProvider,
            countryCode: "AU"
        )
        session.requiredBillingContactFields = []
        mockSession = session

        let provider = makeProvider()
        let card = AWXCard()
        card.number = "4242424242424242"
        card.expiryMonth = "12"
        card.expiryYear = "2030"
        card.cvc = "123"

        let result = await provider.confirmIntentWithCard(card, saveCard: false)
        guard case .failure(let error) = result else {
            XCTFail("Expected failure, got \(result)")
            return
        }
        XCTAssertEqual(error.localizedDescription, "Mock provider error")
    }
    
    // MARK: - confirmIntentWithConsent (PaymentConsent object) Tests
    
    func testConfirmIntentWithConsentForRecurringPayment() async {
        mockPaymentIntent.customerId = "customer_123"
        // Set up recurring options
        mockSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .merchantType),
            returnURL: "https://www.example.com"
        )
        
        // Configure a CardProvider
        let provider = makeProvider()
        
        // Configure mock URL protocol to return success
        apiClient.confirmPaymentIntent.handler = { _ in AWXConfirmPaymentIntentResponse() }
        
        // Create test consent with payment method
        let consent = AWXPaymentConsent()
        consent.id = "consent_123"
        consent.nextTriggeredBy = FormatNextTriggerByType(.customerType)
        
        let method = AWXPaymentMethod()
        method.id = "method_123"
        method.type = AWXCardKey
        
        let card = AWXCard()
        card.cvc = "123"
        card.numberType = "PAN"
        method.card = card
        
        consent.paymentMethod = method
        
        // Call the method under test
        let result = await provider.confirmIntentWithConsent(consent)
        
        // Verify the API client was called correctly
        XCTAssertEqual(result.status, .success)
        XCTAssertNil(result.error)
    }
    
    func testConfirmSubsequentPaymentWithMITConsent() async {
        // Configure a CardProvider
        let provider = makeProvider()
        
        // Configure mock URL protocol to return success
        apiClient.confirmPaymentIntent.handler = { _ in AWXConfirmPaymentIntentResponse() }
        
        // Create test MIT consent
        let consent = AWXPaymentConsent()
        consent.id = "consent_123"
        consent.nextTriggeredBy = FormatNextTriggerByType(.merchantType) // This makes it an MIT consent
        
        let method = AWXPaymentMethod()
        method.id = "method_123"
        method.type = AWXCardKey
        
        consent.paymentMethod = method
        
        // Call the method under test
        let result = await provider.confirmIntentWithConsent(consent)
        
        // Verify the API client was called correctly
        XCTAssertEqual(result.status, .success)
        XCTAssertNil(result.error)
    }
    
    func testConfirmSubsequentPaymentWithCITConsent() async {
        // Configure a CardProvider
        let provider = makeProvider()
        
        // Configure mock URL protocol to return success
        apiClient.confirmPaymentIntent.handler = { _ in AWXConfirmPaymentIntentResponse() }
        
        // Create test CIT consent without method ID
        let consent = AWXPaymentConsent()
        consent.id = "consent_123"
        consent.nextTriggeredBy = FormatNextTriggerByType(.customerType) // This makes it a CIT consent
        
        // Call the method under test
        let result = await provider.confirmIntentWithConsent(consent)
        
        // Verify the API client was called correctly
        XCTAssertEqual(result.status, .success)
        XCTAssertNil(result.error)
    }
    
    func testConfirmIntentWithConsentObjectAndCVCInput() async throws {
        // Configure a CardProvider with a mock delegate that provides a view controller
        let provider = makeProvider(host: mockDelegate)
        
        let consent = AWXPaymentConsent()
        consent.id = "consent_123"
        consent.nextTriggeredBy = FormatNextTriggerByType(.customerType)
        
        let method = AWXPaymentMethod()
        method.id = "method_123"
        method.type = AWXCardKey
        
        let card = AWXCard()
        card.numberType = "PAN"
        method.card = card
        
        consent.paymentMethod = method
        
        // Configure mock URL protocol to return success
        apiClient.confirmPaymentIntent.handler = { _ in AWXConfirmPaymentIntentResponse() }
        
        async let result = provider.confirmIntentWithConsent(consent)
        
        try? await Task.sleep(nanoseconds: 100_000_000)
        try await MainActor.run {
            XCTAssertNotNil(mockDelegate.presentedViewControllerSpy)
            guard let cvcController = mockDelegate.presentedViewControllerSpy?.children.first as? CardCVCViewController else {
                throw "cvc input not work as expected".asError()
            }
            mockDelegate.dismiss(animated: false)
            cvcController.onComplete("123", false)
        }
        let paymentResult = await result
        XCTAssertNil(mockDelegate.presentedViewControllerSpy)
        XCTAssertEqual(paymentResult.status, .success)
        XCTAssertNil(paymentResult.error)
    }
    
    func testConfirmIntentWithConsentObjectAndCVCInputButCancelled() async throws {
        // Configure a CardProvider with a mock delegate that provides a view controller
        let provider = makeProvider(host: mockDelegate)
        
        let consent = AWXPaymentConsent()
        consent.id = "consent_123"
        consent.nextTriggeredBy = FormatNextTriggerByType(.customerType)
        
        let method = AWXPaymentMethod()
        method.id = "method_123"
        method.type = AWXCardKey
        
        let card = AWXCard()
        card.numberType = "PAN"
        method.card = card
        
        consent.paymentMethod = method
        
        async let result = provider.confirmIntentWithConsent(consent)
        
        try? await Task.sleep(nanoseconds: 100_000_000)
        try await MainActor.run {
            XCTAssertNotNil(mockDelegate.presentedViewControllerSpy)
            guard let cvcController = mockDelegate.presentedViewControllerSpy?.children.first as? CardCVCViewController else {
                throw "cvc input not work as expected".asError()
            }
            mockDelegate.dismiss(animated: false)
            cvcController.onComplete("123", true)
        }
        let paymentResult = await result
        guard case .cancel = paymentResult else {
            XCTFail("Expected cancel, got \(paymentResult)")
            return
        }
        XCTAssertNil(mockDelegate.presentedViewControllerSpy)
    }
    
    // MARK: - confirmIntentWithConsent (consentId string) Tests
    
    func testConfirmIntentWithConsentId() async {
        // Configure a CardProvider
        let provider = makeProvider()
        
        // Configure mock URL protocol to return success
        apiClient.confirmPaymentIntent.handler = { _ in AWXConfirmPaymentIntentResponse() }
        
        // Call the method under test
        let result = await provider.confirmIntentWithConsent("consent_123", requiresCVC: false)
        
        // Verify the API client was called correctly
        XCTAssertEqual(result.status, .success)
        XCTAssertNil(result.error)
    }
    
    func testConfirmIntentWithConsentIdAndCVC() async throws {
        // Configure a CardProvider with a mock delegate that provides a view controller
        let provider = makeProvider(host: mockDelegate)
        
        // Configure mock URL protocol to return success
        apiClient.confirmPaymentIntent.handler = { _ in AWXConfirmPaymentIntentResponse() }
        
        async let result = provider.confirmIntentWithConsent("consent_123", requiresCVC: true)
        
        try? await Task.sleep(nanoseconds: 100_000_000)
        try await MainActor.run {
            XCTAssertNotNil(mockDelegate.presentedViewControllerSpy)
            guard let cvcController = mockDelegate.presentedViewControllerSpy?.children.first as? CardCVCViewController else {
                throw "cvc input not work as expected".asError()
            }
            mockDelegate.dismiss(animated: false)
            cvcController.onComplete("123", false)
        }
        let paymentResult = await result
        XCTAssertNil(mockDelegate.presentedViewControllerSpy)
        XCTAssertEqual(paymentResult.status, .success)
        XCTAssertNil(paymentResult.error)
    }
    
    func testConfirmIntentWithConsentIdFailure() async {
        // Configure a CardProvider
        
        let provider = makeProvider()
        
        // Configure mock URL protocol to return failure
        // Leave the default handler, which throws.
        
        // Call the method under test
        let result = await provider.confirmIntentWithConsent("consent_123", requiresCVC: false)
        
        // Verify the API client was called correctly
        guard case .failure = result else {
            XCTFail("Expected failure, got \(result)")
            return
        }
    }
    
    func testConfirmIntentWithConsentIdCancelled() async throws {
        // Configure a CardProvider
        let provider = makeProvider(host: mockDelegate)
        
        async let result = provider.confirmIntentWithConsent("consent_123", requiresCVC: true)
        
        try? await Task.sleep(nanoseconds: 100_000_000)
        try await MainActor.run {
            XCTAssertNotNil(mockDelegate.presentedViewControllerSpy)
            guard let cvcController = mockDelegate.presentedViewControllerSpy?.children.first as? CardCVCViewController else {
                throw "cvc input not work as expected".asError()
            }
            mockDelegate.dismiss(animated: false)
            cvcController.onComplete("123", true)
        }
        let paymentResult = await result
        guard case .cancel = paymentResult else {
            XCTFail("Expected cancel, got \(paymentResult)")
            return
        }
        XCTAssertNil(paymentResult.error)
        XCTAssertNil(mockDelegate.presentedViewControllerSpy)
    }
    
    func testConfirmIntentWithCardReturnsConsentId() async throws {
        let provider = makeProvider()
        let data = try JSONSerialization.data(withJSONObject: [
            "status": "SUCCEEDED",
            "payment_consent_id": "cst_from_confirm"
        ])
        apiClient.confirmPaymentIntent.handler = { _ in
            AWXConfirmPaymentIntentResponse.parse(data) as! AWXConfirmPaymentIntentResponse
        }
        let card = AWXCard()
        card.number = "4242424242424242"
        card.expiryMonth = "12"
        card.expiryYear = "2030"
        card.cvc = "123"

        let result = await provider.confirmIntentWithCard(card, saveCard: false)
        XCTAssertEqual(result.paymentConsentId, "cst_from_confirm")
    }

    func testConfirmIntentWithCardUnknownNextActionFails() async throws {
        let provider = makeProvider()
        let data = try JSONSerialization.data(withJSONObject: [
            "status": "REQUIRES_CUSTOMER_ACTION",
            "payment_consent_id": "cst_from_confirm",
            "next_action": ["type": "unknown_action"]
        ])
        apiClient.confirmPaymentIntent.handler = { _ in
            AWXConfirmPaymentIntentResponse.parse(data) as! AWXConfirmPaymentIntentResponse
        }
        let card = AWXCard()
        card.number = "4242424242424242"
        card.expiryMonth = "12"
        card.expiryYear = "2030"
        card.cvc = "123"

        let result = await provider.confirmIntentWithCard(card, saveCard: false)
        guard case .failure(let error) = result else {
            XCTFail("Expected failure, got \(result)")
            return
        }
        XCTAssertEqual(error.localizedDescription, "Unknown next action type.")
        XCTAssertNil(result.paymentConsentId)
    }

    func testConfirmIntentWithInvalidCardReturnsFailure() async {
        let result = await makeProvider().confirmIntentWithCard(AWXCard(), saveCard: false)
        guard case .failure(let error) = result,
              case CardProvider.ValidationError.invalidCardInfo = error else {
            XCTFail("Expected invalid card info, got \(result)")
            return
        }
    }

    // MARK: - Helper Method Tests
    
    func testCreateRequestForSubsequentTransaction() async throws {
        // Configure a CardProvider
        let provider = makeProvider()

        // Test without CVC
        let request1 = try await provider.createPaymentRequestWithExistingConsent(consentId: "consent_123", cvc: nil)

        // Verify the request properties
        XCTAssertEqual(request1.paymentConsent?.id, "consent_123")
        XCTAssertNotNil(request1.paymentMethod)
        XCTAssertEqual(request1.intentId, mockPaymentIntent.id)
        XCTAssertNotNil(request1.options)

        // Test with CVC
        let request2 = try await provider.createPaymentRequestWithExistingConsent(consentId: "consent_123", cvc: "123")

        // Verify the request properties
        XCTAssertEqual(request2.paymentConsent?.id, "consent_123")
        XCTAssertEqual(request2.paymentMethod?.type, AWXCardKey)
        XCTAssertEqual(request2.paymentMethod?.card?.cvc, "123")
        XCTAssertEqual(request2.intentId, mockPaymentIntent.id)
        XCTAssertNotNil(request2.options)
    }
    
    func testCreateRequestForConsentConversion() async throws {
        // Configure a CardProvider
        let methodType = AWXPaymentMethodType()
        methodType.name = AWXCardKey

        let provider = makeProvider()

        // Test without CVC
        let request1 = try await provider.createPaymentRequestWithConsentCreation(
            methodId: "method_123",
            cvc: nil,
            consentOptions: PaymentConsentOptions(nextTriggeredBy: .customerType)
        )

        // Verify the request properties
        XCTAssertEqual(request1.paymentMethod?.id, "method_123")
        XCTAssertEqual(request1.paymentMethod?.type, AWXCardKey)
        XCTAssertNil(request1.paymentMethod?.card?.cvc)
        XCTAssertEqual(request1.intentId, mockPaymentIntent.id)
        XCTAssertNil(request1.paymentConsent)
        XCTAssertEqual(request1.consentOptions?["next_triggered_by"] as? String, "customer")

        // Test with CVC
        let request2 = try await provider.createPaymentRequestWithConsentCreation(
            methodId: "method_123",
            cvc: "123",
            consentOptions: PaymentConsentOptions(
                nextTriggeredBy: .merchantType,
                merchantTriggerReason: .unscheduled
            )
        )

        // Verify the request properties
        XCTAssertEqual(request2.paymentMethod?.id, "method_123")
        XCTAssertEqual(request2.paymentMethod?.type, AWXCardKey)
        XCTAssertEqual(request2.paymentMethod?.card?.cvc, "123")
        XCTAssertEqual(request2.intentId, mockPaymentIntent.id)
        XCTAssertNil(request2.paymentConsent)
        XCTAssertEqual(request2.consentOptions?["next_triggered_by"] as? String, "merchant")
        XCTAssertEqual(request2.consentOptions?["merchant_trigger_reason"] as? String, "unscheduled")
    }
}
