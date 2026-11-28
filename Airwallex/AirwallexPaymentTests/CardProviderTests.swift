//
//  CardProviderTests.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 28/8/25.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
import UIKit
import XCTest

class CardProviderTests: XCTestCase {
    
    private var mockPaymentIntent: PaymentIntent!
    private var mockSession: Session!
    private var mockDelegate: MockProviderDelegate!
    private var mockMethodType: PaymentMethodTypeConfig!
    private var apiClient: MockAPIClient!
    
    override func setUp() {
        super.setUp()
        
        apiClient = MockAPIClient()
        
        // Create mock payment intent
        mockPaymentIntent = PaymentIntent(
            id: "test_intent_id",
            status: .requiresPaymentMethod,
            amount: Decimal(string: "10.00"),
            currency: "USD",
            clientSecret: "mock_client_secret"
        )
        
        // Create mock session
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            returnURL: "https://example.com"
        )
        mockSession = session
        
        // Create mock delegate
        mockDelegate = MockProviderDelegate()
        
        // Create mock payment method type
        mockMethodType = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "Card",
            transactionMode: .oneOff,
            cardSchemes: [.visa, .mastercard],
            resources: .init()
        )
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
        let methodType = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.applePay,
            displayName: "Apple Pay",
            transactionMode: .oneOff,
            resources: .init()
        )
        
        XCTAssertFalse(CardProvider.canHandle(mockSession, paymentMethod: methodType))
    }
    
    // MARK: - confirmIntentWithCard Tests
    
    func testConfirmIntentWithCard() async {
        // Configure a CardProvider
        let provider = makeProvider()
        
        // Configure mock URL protocol to return success
        apiClient.confirmPaymentIntent.handler = { _ in PaymentIntent(id: "int_test", status: .succeeded) }
        
        // Create test card and billing info
        let billing = ContactInfo(
            firstName: "Test",
            lastName: "User"
        )
        let card = Card(
            number: "4242424242424242",
            expiryMonth: "12",
            expiryYear: "2030",
            cvc: "123",
            billing: billing
        )
        
        // Call the method under test
        let result = await provider.confirmIntentWithCard(card, saveCard: false)
        
        // Verify the API client was called correctly
        XCTAssertTrue(result.isSuccess)
        XCTAssertNil(result.error)
    }
    
    func testConfirmIntentWithCardAndSave() async {
        // Configure a CardProvider
        // Set customer ID for card saving
        mockPaymentIntent = mockPaymentIntent.with(customerId: "customer_123")
        mockSession.paymentIntent = mockPaymentIntent
        
        let provider = makeProvider()
        
        // Configure mock URL protocol to return success
        apiClient.confirmPaymentIntent.handler = { _ in PaymentIntent(id: "int_test", status: .succeeded) }
        
        // Create test card
        let card = Card(
            number: "4242424242424242",
            expiryMonth: "12",
            expiryYear: "2030",
            cvc: "123"
        )
        
        // Call the method under test with saveCard = true
        let result = await provider.confirmIntentWithCard(card, saveCard: true)
        
        // Verify the API client was called correctly
        XCTAssertTrue(result.isSuccess)
        XCTAssertNil(result.error)
    }
    
    func testConfirmIntentWithCardFailure() async {
        // Configure a CardProvider
        let provider = makeProvider()
        
        // Configure mock URL protocol to return failure
        // Leave the default handler, which throws.
        
        // Create test card
        let card = Card(
            number: "4242424242424242",
            expiryMonth: "12",
            expiryYear: "2030",
            cvc: "123"
        )
        
        // Call the method under test
        let result = await provider.confirmIntentWithCard(card, saveCard: false)
        
        // Verify the API client was called correctly
        guard case .failure = result else {
            XCTFail("Expected failure, got \(result)")
            return
        }
    }
    
    func testConfirmIntentWithCardThrowsErrorInCreateRequest() async {
        
        let intentProvider = PaymentIntentProvider.mockWithError()
        let session = Session(
            paymentIntentProvider: intentProvider,
            countryCode: "AU"
        )
        mockSession = session

        let provider = makeProvider()
        let card = Card(
            number: "4242424242424242",
            expiryMonth: "12",
            expiryYear: "2030",
            cvc: "123"
        )

        let result = await provider.confirmIntentWithCard(card, saveCard: false)
        guard case .failure(let error) = result else {
            XCTFail("Expected failure, got \(result)")
            return
        }
        XCTAssertEqual(error.localizedDescription, "Mock provider error")
    }
    
    // MARK: - confirmIntentWithConsent (PaymentConsent object) Tests
    
    func testConfirmIntentWithConsentForRecurringPayment() async {
        mockPaymentIntent = mockPaymentIntent.with(customerId: "customer_123")
        mockSession.paymentIntent = mockPaymentIntent
        // Set up recurring options
        mockSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .merchant),
            returnURL: "https://www.example.com"
        )
        
        // Configure a CardProvider
        let provider = makeProvider()
        
        // Configure mock URL protocol to return success
        apiClient.confirmPaymentIntent.handler = { _ in PaymentIntent(id: "int_test", status: .succeeded) }
        
        // Create test consent with payment method
        let consent = PaymentConsent(
            id: "consent_123",
            paymentMethod: PaymentMethod(
                type: PaymentMethodKeys.card,
                id: "method_123",
                card: Card(cvc: "123", numberType: .pan)
            ),
            nextTriggeredBy: .customer
        )
        
        // Call the method under test
        let result = await provider.confirmIntentWithConsent(consent)
        
        // Verify the API client was called correctly
        XCTAssertTrue(result.isSuccess)
        XCTAssertNil(result.error)
    }
    
    func testConfirmSubsequentPaymentWithMITConsent() async {
        // Configure a CardProvider
        let provider = makeProvider()
        
        // Configure mock URL protocol to return success
        apiClient.confirmPaymentIntent.handler = { _ in PaymentIntent(id: "int_test", status: .succeeded) }
        
        // Create test MIT consent
        let consent = PaymentConsent(
            id: "consent_123",
            paymentMethod: PaymentMethod(
                type: PaymentMethodKeys.card,
                id: "method_123"
            ),
            nextTriggeredBy: .merchant
        )
        
        // Call the method under test
        let result = await provider.confirmIntentWithConsent(consent)
        
        // Verify the API client was called correctly
        XCTAssertTrue(result.isSuccess)
        XCTAssertNil(result.error)
    }
    
    func testConfirmSubsequentPaymentWithCITConsent() async {
        // Configure a CardProvider
        let provider = makeProvider()
        
        // Configure mock URL protocol to return success
        apiClient.confirmPaymentIntent.handler = { _ in PaymentIntent(id: "int_test", status: .succeeded) }
        
        // Create test CIT consent without method ID
        let consent = PaymentConsent(
            id: "consent_123",
            nextTriggeredBy: .customer
        )
        
        // Call the method under test
        let result = await provider.confirmIntentWithConsent(consent)
        
        // Verify the API client was called correctly
        XCTAssertTrue(result.isSuccess)
        XCTAssertNil(result.error)
    }
    
    func testConfirmIntentWithConsentObjectAndCVCInput() async throws {
        // Configure a CardProvider with a mock delegate that provides a view controller
        let provider = makeProvider(host: mockDelegate)
        
        let consent = PaymentConsent(
            id: "consent_123",
            paymentMethod: PaymentMethod(
                type: PaymentMethodKeys.card,
                id: "method_123",
                card: Card(numberType: .pan)
            ),
            nextTriggeredBy: .customer
        )
        
        // Configure mock URL protocol to return success
        apiClient.confirmPaymentIntent.handler = { _ in PaymentIntent(id: "int_test", status: .succeeded) }
        
        async let result = provider.confirmIntentWithConsent(consent)
        
        try? await Task.sleep(nanoseconds: 100_000_000)
        try await MainActor.run {
            XCTAssertNotNil(mockDelegate.presentedViewControllerSpy)
            guard let cvcController = mockDelegate.presentedViewControllerSpy?.children.first as? CardCVCViewController else {
                throw AirwallexError(code: .internalError, message: "cvc input not work as expected")
            }
            mockDelegate.dismiss(animated: false)
            cvcController.onComplete(.success("123"))
        }
        let paymentResult = await result
        XCTAssertNil(mockDelegate.presentedViewControllerSpy)
        XCTAssertTrue(paymentResult.isSuccess)
        XCTAssertNil(paymentResult.error)
    }
    
    func testConfirmIntentWithConsentObjectAndCVCInputButCancelled() async throws {
        // Configure a CardProvider with a mock delegate that provides a view controller
        let provider = makeProvider(host: mockDelegate)
        
        let consent = PaymentConsent(
            id: "consent_123",
            paymentMethod: PaymentMethod(
                type: PaymentMethodKeys.card,
                id: "method_123",
                card: Card(numberType: .pan)
            ),
            nextTriggeredBy: .customer
        )
        
        async let result = provider.confirmIntentWithConsent(consent)
        
        try? await Task.sleep(nanoseconds: 100_000_000)
        try await MainActor.run {
            XCTAssertNotNil(mockDelegate.presentedViewControllerSpy)
            guard let cvcController = mockDelegate.presentedViewControllerSpy?.children.first as? CardCVCViewController else {
                throw AirwallexError(code: .internalError, message: "cvc input not work as expected")
            }
            mockDelegate.dismiss(animated: false)
            cvcController.onComplete(.failure(AirwallexError(code: .cancelled, message: "Cancelled")))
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
        apiClient.confirmPaymentIntent.handler = { _ in PaymentIntent(id: "int_test", status: .succeeded) }
        
        // Call the method under test
        let result = await provider.confirmIntentWithConsent("consent_123", requiresCVC: false)
        
        // Verify the API client was called correctly
        XCTAssertTrue(result.isSuccess)
        XCTAssertNil(result.error)
    }
    
    func testConfirmIntentWithConsentIdAndCVC() async throws {
        // Configure a CardProvider with a mock delegate that provides a view controller
        let provider = makeProvider(host: mockDelegate)
        
        // Configure mock URL protocol to return success
        apiClient.confirmPaymentIntent.handler = { _ in PaymentIntent(id: "int_test", status: .succeeded) }
        
        async let result = provider.confirmIntentWithConsent("consent_123", requiresCVC: true)
        
        try? await Task.sleep(nanoseconds: 100_000_000)
        try await MainActor.run {
            XCTAssertNotNil(mockDelegate.presentedViewControllerSpy)
            guard let cvcController = mockDelegate.presentedViewControllerSpy?.children.first as? CardCVCViewController else {
                throw AirwallexError(code: .internalError, message: "cvc input not work as expected")
            }
            mockDelegate.dismiss(animated: false)
            cvcController.onComplete(.success("123"))
        }
        let paymentResult = await result
        XCTAssertNil(mockDelegate.presentedViewControllerSpy)
        XCTAssertTrue(paymentResult.isSuccess)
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
                throw AirwallexError(code: .internalError, message: "cvc input not work as expected")
            }
            mockDelegate.dismiss(animated: false)
            cvcController.onComplete(.failure(AirwallexError(code: .cancelled, message: "Cancelled")))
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
        apiClient.confirmPaymentIntent.handler = { _ in
            try TestSessionFactory.paymentIntent(json: [
                "id": "int_test",
                "status": "SUCCEEDED",
                "payment_consent_id": "cst_from_confirm"
            ])
        }
        let card = Card(
            number: "4242424242424242",
            expiryMonth: "12",
            expiryYear: "2030",
            cvc: "123"
        )

        let result = await provider.confirmIntentWithCard(card, saveCard: false)
        XCTAssertEqual(result.consentId, "cst_from_confirm")
    }

    func testConfirmIntentWithCardUnknownNextActionFails() async throws {
        let provider = makeProvider()
        apiClient.confirmPaymentIntent.handler = { _ in
            try TestSessionFactory.paymentIntent(json: [
                "id": "int_test",
                "status": "REQUIRES_CUSTOMER_ACTION",
                "payment_consent_id": "cst_from_confirm",
                "next_action": ["type": "unknown_action"]
            ])
        }
        let card = Card(
            number: "4242424242424242",
            expiryMonth: "12",
            expiryYear: "2030",
            cvc: "123"
        )

        let result = await provider.confirmIntentWithCard(card, saveCard: false)
        guard case .failure(let error) = result else {
            XCTFail("Expected failure, got \(result)")
            return
        }
        XCTAssertEqual(error.code, .unsupportedNextAction)
        XCTAssertEqual(error.localizedDescription, "Unknown next action type: unknown_action.")
        XCTAssertNil(result.consentId)
    }

    func testConfirmIntentWithInvalidCardReturnsFailure() async {
        let result = await makeProvider().confirmIntentWithCard(Card(), saveCard: false)
        XCTAssertEqual(result.error?.code, .invalidCard)
    }

    // MARK: - Helper Method Tests
    
    func testCreateRequestForSubsequentTransaction() async throws {
        // Configure a CardProvider
        let provider = makeProvider()

        // Test without CVC
        let request1 = try await provider.createPaymentRequestWithExistingConsent(consentId: "consent_123", cvc: nil)

        // Verify the request properties
        XCTAssertEqual(request1.paymentConsentId, "consent_123")
        XCTAssertNotNil(request1.paymentMethod)
        XCTAssertEqual(request1.paymentIntentId, mockPaymentIntent.id)
        XCTAssertNotNil(request1.paymentMethodOptions)

        // Test with CVC
        let request2 = try await provider.createPaymentRequestWithExistingConsent(consentId: "consent_123", cvc: "123")

        // Verify the request properties
        XCTAssertEqual(request2.paymentConsentId, "consent_123")
        XCTAssertEqual(request2.paymentMethod?.type, PaymentMethodKeys.card)
        XCTAssertEqual(request2.paymentMethod?.card?.cvc, "123")
        XCTAssertEqual(request2.paymentIntentId, mockPaymentIntent.id)
        XCTAssertNotNil(request2.paymentMethodOptions)
    }
    
    func testCreateRequestForConsentConversion() async throws {
        // Configure a CardProvider
        let provider = makeProvider()

        // Test without CVC
        let request1 = try await provider.createPaymentRequestWithConsentCreation(
            methodId: "method_123",
            cvc: nil,
            consentOptions: PaymentConsentOptions(nextTriggeredBy: .customer)
        )

        // Verify the request properties
        XCTAssertEqual(request1.paymentMethod?.id, "method_123")
        XCTAssertEqual(request1.paymentMethod?.type, PaymentMethodKeys.card)
        XCTAssertNil(request1.paymentMethod?.card?.cvc)
        XCTAssertEqual(request1.paymentIntentId, mockPaymentIntent.id)
        XCTAssertNil(request1.paymentConsentId)
        XCTAssertEqual(request1.paymentConsent?.nextTriggeredBy, .customer)

        // Test with CVC
        let request2 = try await provider.createPaymentRequestWithConsentCreation(
            methodId: "method_123",
            cvc: "123",
            consentOptions: PaymentConsentOptions(
                nextTriggeredBy: .merchant,
                merchantTriggerReason: .unscheduled
            )
        )

        // Verify the request properties
        XCTAssertEqual(request2.paymentMethod?.id, "method_123")
        XCTAssertEqual(request2.paymentMethod?.type, PaymentMethodKeys.card)
        XCTAssertEqual(request2.paymentMethod?.card?.cvc, "123")
        XCTAssertEqual(request2.paymentIntentId, mockPaymentIntent.id)
        XCTAssertNil(request2.paymentConsentId)
        XCTAssertEqual(request2.paymentConsent?.nextTriggeredBy, .merchant)
        XCTAssertEqual(request2.paymentConsent?.merchantTriggerReason, .unscheduled)
    }

    // MARK: - Checkout Session Confirm Tests

    func testConfirmCheckoutSessionWithCard() async {
        let checkoutSession = makeCheckoutSession()
        let provider = makeProvider(session: checkoutSession)

        let confirmResponse = makeConfirmResponse(
            paymentConsentId: "cst_checkout_card",
            paymentIntent: .init(id: "int_checkout_card", status: .succeeded)
        )
        apiClient.confirmCheckoutSession.handler = { _ in confirmResponse }

        let card = Card(
            number: "4242424242424242",
            expiryMonth: "12",
            expiryYear: "2030",
            cvc: "123"
        )

        let result = await provider.confirmIntentWithCard(card, saveCard: true)

        XCTAssertTrue(result.isSuccess)
        XCTAssertEqual(result.consentId, "cst_checkout_card")
        XCTAssertEqual(checkoutSession.paymentIntentId, "int_checkout_card")
        XCTAssertEqual(apiClient.confirmCheckoutSession.requests.count, 1)
        XCTAssertEqual(apiClient.confirmCheckoutSession.requests.first?.paymentConsent?.nextTriggeredBy, .customer)
        XCTAssertTrue(apiClient.confirmPaymentIntent.requests.isEmpty)
    }

    func testConfirmCheckoutSessionWithConsentId() async {
        let checkoutSession = makeCheckoutSession()
        let provider = makeProvider(session: checkoutSession)

        let confirmResponse = makeConfirmResponse(
            paymentIntent: .init(id: "int_checkout_consent", status: .succeeded)
        )
        apiClient.confirmCheckoutSession.handler = { _ in confirmResponse }

        let result = await provider.confirmIntentWithConsent("cst_existing", requiresCVC: false)

        XCTAssertTrue(result.isSuccess)
        XCTAssertEqual(apiClient.confirmCheckoutSession.requests.count, 1)
        XCTAssertEqual(apiClient.confirmCheckoutSession.requests.first?.paymentConsentId, "cst_existing")
        XCTAssertTrue(apiClient.confirmPaymentIntent.requests.isEmpty)
    }

    func testConfirmCheckoutSessionWithCardHandlesNextAction() async {
        let checkoutSession = makeCheckoutSession()
        let provider = makeProvider(session: checkoutSession)

        let confirmResponse = makeConfirmResponse(
            paymentIntent: .init(
                id: "int_checkout_3ds",
                status: .requiresCustomerAction,
                nextAction: NextAction(type: "unknown_action")
            )
        )
        apiClient.confirmCheckoutSession.handler = { _ in confirmResponse }

        let card = Card(
            number: "4242424242424242",
            expiryMonth: "12",
            expiryYear: "2030",
            cvc: "123"
        )

        let result = await provider.confirmIntentWithCard(card, saveCard: false)
        guard case .failure(let error) = result else {
            XCTFail("Expected failure, got \(result)")
            return
        }
        XCTAssertEqual(error.localizedDescription, "Unknown next action type: unknown_action.")
        XCTAssertEqual(checkoutSession.paymentIntentId, "int_checkout_3ds")
    }

    func testConfirmRecurringSessionWithCardPreservesPaymentConsentOptionsWhenSaveCardIsTrue() async {
        let consentOptions = PaymentConsentOptions(
            nextTriggeredBy: .merchant,
            merchantTriggerReason: .scheduled
        )
        let recurringSession = Session(
            paymentIntent: PaymentIntent(
                id: "int_recurring",
                status: .requiresPaymentMethod,
                amount: 100,
                currency: "AUD",
                customerId: "cus_recurring",
                clientSecret: "secret_recurring"
            ),
            countryCode: "AU",
            paymentConsentOptions: consentOptions
        )
        let provider = makeProvider(session: recurringSession)
        apiClient.confirmPaymentIntent.handler = { _ in
            PaymentIntent(id: "int_recurring", status: .succeeded)
        }

        let card = Card(
            number: "4242424242424242",
            expiryMonth: "12",
            expiryYear: "2030",
            cvc: "123"
        )

        let result = await provider.confirmIntentWithCard(card, saveCard: true)

        XCTAssertTrue(result.isSuccess)
        XCTAssertEqual(apiClient.confirmPaymentIntent.requests.count, 1)
        let sentConsent = apiClient.confirmPaymentIntent.requests.first?.paymentConsent
        XCTAssertEqual(sentConsent?.nextTriggeredBy, .merchant)
        XCTAssertEqual(sentConsent?.merchantTriggerReason, .scheduled)
    }

    private func makeCheckoutSession() -> Session {
        let session = Session(checkoutToken: "checkout-token")
        session.apply(makeCheckoutResponse())
        return session
    }

    private func makeConfirmResponse(
        paymentConsentId: String? = nil,
        paymentIntent: PaymentIntent? = nil
    ) -> ConfirmCheckoutResponse {
        ConfirmCheckoutResponse(
            amount: 10,
            currency: "USD",
            status: .completed,
            paymentStatus: .paid,
            paymentIntent: paymentIntent,
            paymentConsentId: paymentConsentId
        )
    }

    private func makeCheckoutResponse(
        paymentConsentId: String? = nil,
        paymentIntent: PaymentIntent? = nil
    ) -> CheckoutSessionResponse {
        CheckoutSessionResponse(
            sellerId: "seller",
            mode: .payment,
            status: .requested,
            expiresAt: "2026-10-26T00:00:00Z",
            configuration: .init(),
            dataCollection: .init(),
            amount: Decimal(string: "10.00"),
            currency: "USD",
            ipCountryCode: "US",
            clientSecret: "pa-secret",
            customerId: "cus_123",
            paymentConsentId: paymentConsentId,
            paymentIntent: paymentIntent
        )
    }
}
