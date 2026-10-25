//
//  LPMProviderTests.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 14/9/26.
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
#if canImport(AirwallexCoreSwift)
import AirwallexCoreSwift
#endif
@testable import AirwallexPayment
import XCTest

class LPMProviderTests: XCTestCase {

    private var mockPaymentIntent: AWXPaymentIntent!
    private var mockSession: Session!
    private var mockMethodType: AWXPaymentMethodType!
    private var apiClient: MockAPIClient!

    override func setUp() {
        super.setUp()
        apiClient = MockAPIClient()

        mockPaymentIntent = AWXPaymentIntent()
        mockPaymentIntent.id = "test_intent_id"
        mockPaymentIntent.amount = NSDecimalNumber(string: "10.00")
        mockPaymentIntent.currency = "USD"
        mockPaymentIntent.clientSecret = "mock_client_secret"
        mockPaymentIntent.customerId = "customer_123"

        mockSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            returnURL: "https://example.com/return"
        )

        mockMethodType = AWXPaymentMethodType()
        mockMethodType.name = "paypal"
        mockMethodType.resources = AWXResources()
        mockMethodType.resources.hasSchema = true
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
        mockMethodType.name = PaymentMethodKeys.card
        XCTAssertFalse(LPMProvider.canHandle(mockSession, paymentMethod: mockMethodType))
    }

    func testCanHandleWithApplePayMethod() {
        mockMethodType.name = PaymentMethodKeys.applePay
        XCTAssertFalse(LPMProvider.canHandle(mockSession, paymentMethod: mockMethodType))
    }

    func testCanHandleWithoutSchema() {
        mockMethodType.resources.hasSchema = false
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
        mockMethodType.name = PaymentMethodKeys.card
        mockMethodType.resources.hasSchema = true
        XCTAssertThrowsError(try LPMProvider.validate(name: PaymentMethodKeys.card, paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case LPMProvider.ValidationError.invalidMethodType = error else {
                XCTFail("Expected invalidMethodType, but got \(error)")
                return
            }
        }

        mockMethodType.name = PaymentMethodKeys.applePay
        XCTAssertThrowsError(try LPMProvider.validate(name: PaymentMethodKeys.applePay, paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case LPMProvider.ValidationError.invalidMethodType = error else {
                XCTFail("Expected invalidMethodType, but got \(error)")
                return
            }
        }
    }

    func testValidateWithInvalidSession() {
        mockPaymentIntent.id = ""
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
        apiClient.confirmPaymentIntent.handler = { _ in AWXConfirmPaymentIntentResponse() }

        let result = await provider.confirmPaymentIntent(with: "paypal", additionalInfo: ["shopper_name": "John"])

        XCTAssertTrue(result.isSuccess)
        XCTAssertNil(result.error)
        XCTAssertEqual(apiClient.confirmPaymentIntent.requests.last?.path(), "/api/v1/pa/payment_intents/test_intent_id/confirm")
    }

    func testOneOffConfirmWithPaymentMethod() async {
        let provider = makeProvider()
        apiClient.confirmPaymentIntent.handler = { _ in AWXConfirmPaymentIntentResponse() }

        let method = AWXPaymentMethod()
        method.type = "paypal"
        let result = await provider.confirmPaymentIntent(with: method)

        XCTAssertTrue(result.isSuccess)
        XCTAssertEqual(apiClient.confirmPaymentIntent.requests.last?.path(), "/api/v1/pa/payment_intents/test_intent_id/confirm")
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
        apiClient.confirmPaymentIntent.handler = { _ in AWXConfirmPaymentIntentResponse() }

        let result = await provider.confirmPaymentIntent(with: "paypal", additionalInfo: nil)

        XCTAssertTrue(result.isSuccess)
        let request = apiClient.confirmPaymentIntent.requests.last
        XCTAssertEqual(request?.path(), "/api/v1/pa/payment_intents/test_intent_id/confirm")
        XCTAssertEqual(request?.consentOptions?["next_triggered_by"] as? String, "merchant")
        XCTAssertNil(request?.consentOptions?["merchant_trigger_reason"])
    }

    // MARK: - Helpers

    private func makeProvider() -> LPMProvider {
        LPMProvider(
            context: PaymentContext(session: mockSession, hostViewController: nil, apiClient: apiClient)
        )
    }
}
