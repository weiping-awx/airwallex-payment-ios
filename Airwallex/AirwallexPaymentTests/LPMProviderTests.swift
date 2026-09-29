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

    override func setUp() {
        super.setUp()
        MockURLProtocol.resetMockResponses()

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

        let sessionConfiguration = URLSessionConfiguration.ephemeral
        sessionConfiguration.protocolClasses = [MockURLProtocol.self]
        mockSession.urlSessionConfiguration = sessionConfiguration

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
        MockURLProtocol.resetMockResponses()
    }

    // MARK: - canHandle

    func testCanHandleWithValidSchemaMethod() {
        XCTAssertTrue(LPMProvider.canHandle(mockSession, paymentMethod: mockMethodType))
    }

    func testCanHandleWithCardMethod() {
        mockMethodType.name = AWXCardKey
        XCTAssertFalse(LPMProvider.canHandle(mockSession, paymentMethod: mockMethodType))
    }

    func testCanHandleWithApplePayMethod() {
        mockMethodType.name = AWXApplePayKey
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
        mockMethodType.name = AWXCardKey
        mockMethodType.resources.hasSchema = true
        XCTAssertThrowsError(try LPMProvider.validate(name: AWXCardKey, paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case LPMProvider.ValidationError.invalidMethodType = error else {
                XCTFail("Expected invalidMethodType, but got \(error)")
                return
            }
        }

        mockMethodType.name = AWXApplePayKey
        XCTAssertThrowsError(try LPMProvider.validate(name: AWXApplePayKey, paymentMethodType: mockMethodType, session: mockSession)) { error in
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
        MockURLProtocol.mockSuccess()

        let result = await provider.confirmPaymentIntent(with: "paypal", additionalInfo: ["shopper_name": "John"])

        XCTAssertEqual(result.status, .success)
        XCTAssertNil(result.error)
        XCTAssertEqual(MockURLProtocol.lastRequest?.url?.path, "/api/v1/pa/payment_intents/test_intent_id/confirm")
    }

    func testOneOffConfirmWithPaymentMethod() async {
        let provider = makeProvider()
        MockURLProtocol.mockSuccess()

        let method = AWXPaymentMethod()
        method.type = "paypal"
        let result = await provider.confirmPaymentIntent(with: method)

        XCTAssertEqual(result.status, .success)
        XCTAssertEqual(MockURLProtocol.lastRequest?.url?.path, "/api/v1/pa/payment_intents/test_intent_id/confirm")
    }

    func testOneOffConfirmFailure() async {
        let provider = makeProvider()
        MockURLProtocol.mockFailure()

        let result = await provider.confirmPaymentIntent(with: "paypal", additionalInfo: nil)

        XCTAssertEqual(result.status, .failure)
        XCTAssertNotNil(result.error)
    }

    // MARK: - Recurring create-then-verify

    func testRecurringCreateThenVerify() async {
        mockSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            paymentConsentOptions: PaymentConsentOptions(
                nextTriggeredBy: .customerType,
                merchantTriggerReason: .unscheduled
            ),
            returnURL: "https://example.com/return"
        )
        let provider = makeProvider()

        let successResponse = HTTPURLResponse(
            url: URL(string: "https://www.example.com")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )
        MockURLProtocol.mockResponseMap = [
            "/api/v1/pa/payment_consents/create": (
                jsonData(["id": "cst_123", "customer_id": "customer_123", "status": "PENDING"]),
                successResponse,
                nil
            ),
            "/api/v1/pa/payment_consents/cst_123/verify": (
                jsonData(["id": "cst_123", "status": "VERIFIED", "initial_payment_intent_id": "int_verify"]),
                successResponse,
                nil
            )
        ]

        let result = await provider.confirmPaymentIntent(with: "paypal", additionalInfo: nil)

        guard case .success(let consentId) = result else {
            XCTFail("Expected success, got \(result)")
            return
        }
        XCTAssertEqual(consentId, "cst_123")
        XCTAssertEqual(initialPaymentIntentId(of: provider.session), "int_verify")
        XCTAssertEqual(MockURLProtocol.lastRequest?.url?.path, "/api/v1/pa/payment_consents/cst_123/verify")
    }

    func testRecurringCreateFailureDoesNotVerify() async {
        mockSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .merchantType),
            returnURL: "https://example.com/return"
        )
        let provider = makeProvider()
        MockURLProtocol.mockFailure()

        let result = await provider.confirmPaymentIntent(with: "paypal", additionalInfo: nil)

        XCTAssertEqual(result.status, .failure)
        XCTAssertNotNil(result.error)
        XCTAssertNil(result.paymentConsentId)
        XCTAssertEqual(MockURLProtocol.lastRequest?.url?.path, "/api/v1/pa/payment_consents/create")
    }

    // MARK: - Helpers

    private func makeProvider() -> LPMProvider {
        if mockSession.urlSessionConfiguration == nil {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.protocolClasses = [MockURLProtocol.self]
            mockSession.urlSessionConfiguration = configuration
        }
        return LPMProvider(
            context: PaymentContext(session: mockSession, hostViewController: nil)
        )
    }

    private func initialPaymentIntentId(of session: Session) -> String? {
        Mirror(reflecting: session).children.first { $0.label == "initialPaymentIntentId" }?.value as? String
    }

    private func jsonData(_ object: [String: Any]) -> Data {
        try! JSONSerialization.data(withJSONObject: object)
    }
}
