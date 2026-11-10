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
    
    private var mockPaymentIntent: PaymentIntent!
    private var mockSession: Session!
    private var mockDelegate: MockProviderDelegate!
    private var mockMethodType: AWXPaymentMethodType!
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
        let methodType = AWXPaymentMethodType()
        methodType.name = PaymentMethodKeys.card
        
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
        methodType.name = PaymentMethodKeys.applePay // Not a card method
        
        XCTAssertFalse(CardProvider.canHandle(mockSession, paymentMethod: methodType))
    }
    
    // MARK: - confirmIntentWithCard Tests
    
    func testConfirmIntentWithCard() async {
        // Configure a CardProvider
        let provider = makeProvider()
        
        // Configure mock URL protocol to return success
        apiClient.confirmPaymentIntent.handler = { _ in PaymentIntent(id: "int_test", status: .succeeded) }
        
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
        let card = AWXCard()
        card.number = "4242424242424242"
        card.expiryMonth = "12"
        card.expiryYear = "2030"
        card.cvc = "123"
        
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
        let consent = AWXPaymentConsent()
        consent.id = "consent_123"
        consent.nextTriggeredBy = NextTriggerBy.customer.rawValue
        
        let method = AWXPaymentMethod()
        method.id = "method_123"
        method.type = PaymentMethodKeys.card
        
        let card = AWXCard()
        card.cvc = "123"
        card.numberType = "PAN"
        method.card = card
        
        consent.paymentMethod = method
        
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
        let consent = AWXPaymentConsent()
        consent.id = "consent_123"
        consent.nextTriggeredBy = NextTriggerBy.merchant.rawValue // This makes it an MIT consent
        
        let method = AWXPaymentMethod()
        method.id = "method_123"
        method.type = PaymentMethodKeys.card
        
        consent.paymentMethod = method
        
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
        let consent = AWXPaymentConsent()
        consent.id = "consent_123"
        consent.nextTriggeredBy = NextTriggerBy.customer.rawValue // This makes it a CIT consent
        
        // Call the method under test
        let result = await provider.confirmIntentWithConsent(consent)
        
        // Verify the API client was called correctly
        XCTAssertTrue(result.isSuccess)
        XCTAssertNil(result.error)
    }
    
    func testConfirmIntentWithConsentObjectAndCVCInput() async throws {
        // Configure a CardProvider with a mock delegate that provides a view controller
        let provider = makeProvider(host: mockDelegate)
        
        let consent = AWXPaymentConsent()
        consent.id = "consent_123"
        consent.nextTriggeredBy = NextTriggerBy.customer.rawValue
        
        let method = AWXPaymentMethod()
        method.id = "method_123"
        method.type = PaymentMethodKeys.card
        
        let card = AWXCard()
        card.numberType = "PAN"
        method.card = card
        
        consent.paymentMethod = method
        
        // Configure mock URL protocol to return success
        apiClient.confirmPaymentIntent.handler = { _ in PaymentIntent(id: "int_test", status: .succeeded) }
        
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
        XCTAssertTrue(paymentResult.isSuccess)
        XCTAssertNil(paymentResult.error)
    }
    
    func testConfirmIntentWithConsentObjectAndCVCInputButCancelled() async throws {
        // Configure a CardProvider with a mock delegate that provides a view controller
        let provider = makeProvider(host: mockDelegate)
        
        let consent = AWXPaymentConsent()
        consent.id = "consent_123"
        consent.nextTriggeredBy = NextTriggerBy.customer.rawValue
        
        let method = AWXPaymentMethod()
        method.id = "method_123"
        method.type = PaymentMethodKeys.card
        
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
                throw "cvc input not work as expected".asError()
            }
            mockDelegate.dismiss(animated: false)
            cvcController.onComplete("123", false)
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
        apiClient.confirmPaymentIntent.handler = { _ in
            try TestSessionFactory.paymentIntent(json: [
                "id": "int_test",
                "status": "SUCCEEDED",
                "payment_consent_id": "cst_from_confirm"
            ])
        }
        let card = AWXCard()
        card.number = "4242424242424242"
        card.expiryMonth = "12"
        card.expiryYear = "2030"
        card.cvc = "123"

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
        XCTAssertNil(result.consentId)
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
        XCTAssertEqual(request1.paymentIntentId, mockPaymentIntent.id)
        XCTAssertNotNil(request1.options)

        // Test with CVC
        let request2 = try await provider.createPaymentRequestWithExistingConsent(consentId: "consent_123", cvc: "123")

        // Verify the request properties
        XCTAssertEqual(request2.paymentConsent?.id, "consent_123")
        XCTAssertEqual(request2.paymentMethod?.type, PaymentMethodKeys.card)
        XCTAssertEqual(request2.paymentMethod?.card?.cvc, "123")
        XCTAssertEqual(request2.paymentIntentId, mockPaymentIntent.id)
        XCTAssertNotNil(request2.options)
    }
    
    func testCreateRequestForConsentConversion() async throws {
        // Configure a CardProvider
        let methodType = AWXPaymentMethodType()
        methodType.name = PaymentMethodKeys.card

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
        XCTAssertNil(request1.paymentConsent)
        XCTAssertEqual(request1.consentOptions?.nextTriggeredBy, .customer)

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
        XCTAssertNil(request2.paymentConsent)
        XCTAssertEqual(request2.consentOptions?.nextTriggeredBy, .merchant)
        XCTAssertEqual(request2.consentOptions?.merchantTriggerReason, .unscheduled)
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

        let card = AWXCard()
        card.number = "4242424242424242"
        card.expiryMonth = "12"
        card.expiryYear = "2030"
        card.cvc = "123"

        let result = await provider.confirmIntentWithCard(card, saveCard: true)

        XCTAssertTrue(result.isSuccess)
        XCTAssertEqual(result.consentId, "cst_checkout_card")
        XCTAssertEqual(checkoutSession.paymentIntentId, "int_checkout_card")
        XCTAssertEqual(apiClient.confirmCheckoutSession.requests.count, 1)
        XCTAssertEqual(apiClient.confirmCheckoutSession.requests.first?.consentOptions?.nextTriggeredBy, .customer)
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
        XCTAssertEqual(apiClient.confirmCheckoutSession.requests.first?.paymentConsent?.id, "cst_existing")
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
        XCTAssertEqual(checkoutSession.paymentIntentId, "int_checkout_3ds")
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
            uiMode: "HOSTED",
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
