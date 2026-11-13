//
//  LPMProviderTests.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 14/9/26.
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
#if canImport(AirwallexCoreSwift)
@testable import AirwallexCoreSwift
#endif
@testable import AirwallexPayment
import XCTest

class LPMProviderTests: XCTestCase {

    private var mockPaymentIntent: PaymentIntent!
    private var mockSession: Session!
    private var mockMethodType: PaymentMethodTypeConfig!
    private var apiClient: MockAPIClient!

    override func setUp() {
        super.setUp()
        apiClient = MockAPIClient()

        mockPaymentIntent = PaymentIntent(
            id: "test_intent_id",
            status: .requiresPaymentMethod,
            amount: Decimal(string: "10.00"),
            currency: "USD",
            customerId: "customer_123",
            clientSecret: "mock_client_secret"
        )

        mockSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            returnURL: "https://example.com/return"
        )

        mockMethodType = PaymentMethodTypeConfig(
            name: "paypal",
            displayName: "PayPal",
            resources: .init(hasSchema: true)
        )
    }

    override func tearDown() {
        super.tearDown()
        mockPaymentIntent = nil
        mockSession = nil
        mockMethodType = nil
        apiClient = nil
    }

    // MARK: - canHandle

    func testCanHandleWithValidSchemaMethod() {
        XCTAssertTrue(LPMProvider.canHandle(mockSession, paymentMethod: mockMethodType))
    }

    func testCanHandleWithCardMethod() {
        mockMethodType = mockMethodType.with(name: PaymentMethodKeys.card)
        XCTAssertFalse(LPMProvider.canHandle(mockSession, paymentMethod: mockMethodType))
    }

    func testCanHandleWithApplePayMethod() {
        mockMethodType = mockMethodType.with(name: PaymentMethodKeys.applePay)
        XCTAssertFalse(LPMProvider.canHandle(mockSession, paymentMethod: mockMethodType))
    }

    func testCanHandleWithoutSchema() {
        mockMethodType = mockMethodType.with(hasSchema: false)
        XCTAssertFalse(LPMProvider.canHandle(mockSession, paymentMethod: mockMethodType))
    }

    // MARK: - Validation

    func testValidateWithValidMethodName() {
        XCTAssertNoThrow(try LPMProvider.validate(name: "paypal", paymentMethodType: mockMethodType, session: mockSession))
    }

    func testValidateWithMismatchedMethodName() {
        XCTAssertThrowsError(try LPMProvider.validate(name: "wechatpay", paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case LPMProvider.ValidationError.invalidMethodType = error else {
                XCTFail("Expected LPMProvider.ValidationError.invalidMethodType, but got \(error)")
                return
            }
        }
    }

    func testValidateRejectsCardAndApplePay() {
        mockMethodType = mockMethodType.with(name: PaymentMethodKeys.card)
        mockMethodType = mockMethodType.with(hasSchema: true)
        XCTAssertThrowsError(try LPMProvider.validate(name: PaymentMethodKeys.card, paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case LPMProvider.ValidationError.invalidMethodType = error else {
                XCTFail("Expected invalidMethodType, but got \(error)")
                return
            }
        }

        mockMethodType = mockMethodType.with(name: PaymentMethodKeys.applePay)
        XCTAssertThrowsError(try LPMProvider.validate(name: PaymentMethodKeys.applePay, paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case LPMProvider.ValidationError.invalidMethodType = error else {
                XCTFail("Expected invalidMethodType, but got \(error)")
                return
            }
        }
    }

    func testValidateWithInvalidSession() {
        mockPaymentIntent = mockPaymentIntent.with(id: "")
        mockSession.paymentIntent = mockPaymentIntent
        XCTAssertThrowsError(try LPMProvider.validate(name: "paypal", paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case LPMProvider.ValidationError.invalidSession = error else {
                XCTFail("Expected LPMProvider.ValidationError.invalidSession, but got \(error)")
                return
            }
        }
    }

    // MARK: - One-off confirm

    func testOneOffConfirmSucceeds() async {
        let provider = makeProvider()
        apiClient.confirmPaymentIntent.handler = { _ in PaymentIntent(id: "int_test", status: .succeeded) }

        let result = await provider.confirmPaymentIntent(with: "paypal", additionalInfo: ["shopper_name": "John"])

        XCTAssertTrue(result.isSuccess)
        XCTAssertNil(result.error)
        XCTAssertEqual(apiClient.confirmPaymentIntent.requests.last?.path, "/api/v1/pa/payment_intents/test_intent_id/confirm")
    }

    func testOneOffConfirmWithPaymentMethod() async {
        let provider = makeProvider()
        apiClient.confirmPaymentIntent.handler = { _ in PaymentIntent(id: "int_test", status: .succeeded) }

        let method = AWXPaymentMethod()
        method.type = "paypal"
        let result = await provider.confirmPaymentIntent(with: method)

        XCTAssertTrue(result.isSuccess)
        XCTAssertEqual(apiClient.confirmPaymentIntent.requests.last?.path, "/api/v1/pa/payment_intents/test_intent_id/confirm")
    }

    func testOneOffConfirmFailure() async {
        let provider = makeProvider()

        let result = await provider.confirmPaymentIntent(with: "paypal", additionalInfo: nil)

        XCTAssertTrue(result.isFailure)
        XCTAssertNotNil(result.error)
    }

    // MARK: - Recurring confirm

    func testRecurringConfirmSendsMerchantConsentOptions() async {
        mockSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .customer),
            returnURL: "https://example.com/return"
        )
        let provider = makeProvider()
        apiClient.confirmPaymentIntent.handler = { _ in PaymentIntent(id: "int_test", status: .succeeded) }

        let result = await provider.confirmPaymentIntent(with: "paypal", additionalInfo: nil)

        XCTAssertTrue(result.isSuccess)
        let request = apiClient.confirmPaymentIntent.requests.last
        XCTAssertEqual(request?.path, "/api/v1/pa/payment_intents/test_intent_id/confirm")
        XCTAssertEqual(request?.consentOptions?.nextTriggeredBy, .merchant)
        XCTAssertEqual(request?.consentOptions?.merchantTriggerReason, .undefined)
    }

    // MARK: - Checkout Session confirm

    func testCheckoutSessionConfirmSucceeds() async {
        let checkoutSession = Session(checkoutToken: "checkout-token")
        checkoutSession.apply(makeCheckoutResponse(mode: .subscription))
        mockSession = checkoutSession
        let provider = makeProvider()

        let confirmResponse = makeConfirmResponse(
            paymentConsentId: "cst_lpm_checkout",
            paymentIntent: .init(id: "int_lpm_checkout", status: .succeeded)
        )
        apiClient.confirmCheckoutSession.handler = { _ in confirmResponse }

        let result = await provider.confirmPaymentIntent(with: "paypal", additionalInfo: ["shopper_name": "John"])

        XCTAssertTrue(result.isSuccess)
        XCTAssertEqual(result.consentId, "cst_lpm_checkout")
        XCTAssertEqual(checkoutSession.paymentIntentId, "int_lpm_checkout")
        let request = apiClient.confirmCheckoutSession.requests.last
        XCTAssertEqual(request?.path, "/api/v1/payer/checkout_sessions/confirm")
        XCTAssertEqual(request?.consentOptions?.nextTriggeredBy, .merchant)
        XCTAssertTrue(apiClient.confirmPaymentIntent.requests.isEmpty)
    }

    func testCheckoutSessionConfirmHandlesNextAction() async {
        let checkoutSession = Session(checkoutToken: "checkout-token")
        checkoutSession.apply(makeCheckoutResponse())
        mockSession = checkoutSession
        let provider = makeProvider()

        let confirmResponse = makeConfirmResponse(
            paymentIntent: .init(
                id: "int_lpm_redirect",
                status: .requiresCustomerAction,
                nextAction: NextAction(type: "redirect")
            )
        )
        apiClient.confirmCheckoutSession.handler = { _ in confirmResponse }

        let result = await provider.confirmPaymentIntent(with: "paypal", additionalInfo: nil)

        XCTAssertTrue(result.isFailure)
        XCTAssertEqual(result.error?.localizedDescription, "Missing redirect URL.")
        XCTAssertEqual(checkoutSession.paymentIntentId, "int_lpm_redirect")
    }

    // MARK: - Helpers

    private func makeProvider() -> LPMProvider {
        LPMProvider(
            context: PaymentContext(session: mockSession, hostViewController: nil, apiClient: apiClient)
        )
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
        mode: CheckoutSessionResponse.Mode = .payment,
        paymentConsentId: String? = nil,
        paymentIntent: PaymentIntent? = nil
    ) -> CheckoutSessionResponse {
        CheckoutSessionResponse(
            sellerId: "seller",
            uiMode: "HOSTED",
            mode: mode,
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
            paymentIntent: paymentIntent,
            returnURL: URL(string: "https://example.com/return")
        )
    }
}

private extension PaymentMethodTypeConfig {
    func with(name: String? = nil, hasSchema: Bool? = nil) -> PaymentMethodTypeConfig {
        PaymentMethodTypeConfig(
            name: name ?? self.name,
            displayName: displayName,
            transactionMode: transactionMode,
            active: active,
            cardSchemes: cardSchemes,
            resources: .init(hasSchema: hasSchema ?? resources.hasSchema, logoURL: resources.logoURL)
        )
    }
}
