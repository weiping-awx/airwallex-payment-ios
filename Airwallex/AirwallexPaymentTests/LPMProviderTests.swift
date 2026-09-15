//
//  LPMProviderTests.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 14/9/26.
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
import UIKit
import XCTest

class LPMProviderTests: XCTestCase {

    private var mockPaymentIntent: AWXPaymentIntent!
    private var mockSession: Session!
    private var mockApiClient: AWXAPIClient!
    private var mockDelegate: MockProviderDelegate!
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
        let clientConfiguration = AWXAPIClientConfiguration()
        clientConfiguration.sessionConfiguration = sessionConfiguration
        mockApiClient = AWXAPIClient(configuration: clientConfiguration)

        mockDelegate = MockProviderDelegate()

        mockMethodType = AWXPaymentMethodType()
        mockMethodType.name = "paypal"
        mockMethodType.resources = AWXResources()
        mockMethodType.resources.hasSchema = true
    }

    override func tearDown() {
        super.tearDown()
        mockPaymentIntent = nil
        mockSession = nil
        mockApiClient = nil
        mockDelegate = nil
        mockMethodType = nil
        MockURLProtocol.resetMockResponses()
    }

    // MARK: - canHandle

    func testCanHandleWithValidSchemaMethod() {
        XCTAssertTrue(LPMProvider.canHandle(mockSession, paymentMethod: mockMethodType))
    }

    func testCanHandleWithInvalidSession() {
        XCTAssertFalse(LPMProvider.canHandle(FakeAWXSession(), paymentMethod: mockMethodType))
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
        let provider = makeProvider()
        XCTAssertNoThrow(try provider.validate(name: "paypal"))
    }

    func testValidateWithMismatchedMethodName() {
        let provider = makeProvider()
        XCTAssertThrowsError(try provider.validate(name: "wechatpay")) { error in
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

    func testOneOffConfirmSendsReturnURLAndFlowMetadata() async throws {
        let provider = makeProvider()
        MockURLProtocol.mockSuccess()

        await provider.confirmPaymentIntent(with: "paypal", additionalInfo: ["shopper_name": "John"])

        await MainActor.run {
            XCTAssertEqual(mockDelegate.didStartRequest, 2)
            XCTAssertEqual(mockDelegate.didEndRequest, 2)
            XCTAssertEqual(mockDelegate.completionStatus, .success)
            XCTAssertNil(mockDelegate.completionError)
        }

        let body = try lastRequestJSON()
        XCTAssertEqual(MockURLProtocol.lastRequest?.url?.path, "/api/v1/pa/payment_intents/test_intent_id/confirm")
        XCTAssertEqual(body["return_url"] as? String, "https://example.com/return")
        let paymentMethod = try XCTUnwrap(body["payment_method"] as? [String: Any])
        XCTAssertEqual(paymentMethod["type"] as? String, "paypal")
        let paypal = try XCTUnwrap(paymentMethod["paypal"] as? [String: String])
        XCTAssertEqual(paypal["shopper_name"], "John")
        XCTAssertEqual(paypal["flow"], AWXPaymentMethodFlow.app.rawValue)
        XCTAssertEqual(paypal["os_type"], "ios")
        XCTAssertNil(body["payment_consent"])
    }

    func testOneOffConfirmWithPaymentMethod() async throws {
        let provider = makeProvider()
        MockURLProtocol.mockSuccess()

        let method = AWXPaymentMethod()
        method.type = "paypal"
        await provider.confirmPaymentIntent(with: method)

        await MainActor.run {
            XCTAssertEqual(mockDelegate.completionStatus, .success)
        }
        XCTAssertEqual(MockURLProtocol.lastRequest?.url?.path, "/api/v1/pa/payment_intents/test_intent_id/confirm")
    }

    func testOneOffConfirmFailure() async {
        let provider = makeProvider()
        MockURLProtocol.mockFailure()

        await provider.confirmPaymentIntent(with: "paypal", additionalInfo: nil)

        await MainActor.run {
            XCTAssertEqual(mockDelegate.completionStatus, .failure)
            XCTAssertNotNil(mockDelegate.completionError)
        }
    }

    func testConfirmWithInvalidMethodNameDoesNotSendRequest() async {
        let provider = makeProvider()
        MockURLProtocol.mockSuccess()

        await provider.confirmPaymentIntent(with: "wechatpay", additionalInfo: nil)

        await MainActor.run {
            XCTAssertEqual(mockDelegate.completionStatus, .failure)
            XCTAssertNotNil(mockDelegate.completionError)
            XCTAssertEqual(mockDelegate.didStartRequest, 0)
        }
        XCTAssertNil(MockURLProtocol.lastRequest)
    }

    // MARK: - Recurring create-then-verify

    func testRecurringCreateThenVerify() async throws {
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
                jsonData(["status": "VERIFIED", "initial_payment_intent_id": "int_verify"]),
                successResponse,
                nil
            )
        ]

        await provider.confirmPaymentIntent(with: "paypal", additionalInfo: nil)

        await MainActor.run {
            XCTAssertEqual(mockDelegate.completionStatus, .success)
            XCTAssertEqual(mockDelegate.paymentConsentId, "cst_123")
            XCTAssertEqual(mockDelegate.paymentIntentId, "int_verify")
            XCTAssertNil(mockDelegate.completionError)
        }

        XCTAssertEqual(MockURLProtocol.lastRequest?.url?.path, "/api/v1/pa/payment_consents/cst_123/verify")
        let body = try lastRequestJSON()
        XCTAssertEqual(body["return_url"] as? String, "https://example.com/return")
        XCTAssertNil(body["verification_options"])
        let paymentMethod = try XCTUnwrap(body["payment_method"] as? [String: Any])
        XCTAssertEqual(paymentMethod["type"] as? String, "paypal")
        let paypal = try XCTUnwrap(paymentMethod["paypal"] as? [String: String])
        XCTAssertEqual(paypal["flow"], AWXPaymentMethodFlow.app.rawValue)
        XCTAssertEqual(paypal["os_type"], "ios")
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

        await provider.confirmPaymentIntent(with: "paypal", additionalInfo: nil)

        await MainActor.run {
            XCTAssertEqual(mockDelegate.completionStatus, .failure)
            XCTAssertNotNil(mockDelegate.completionError)
            XCTAssertNil(mockDelegate.paymentConsentId)
        }
        XCTAssertEqual(MockURLProtocol.lastRequest?.url?.path, "/api/v1/pa/payment_consents/create")
    }

    // MARK: - Helpers

    private func makeProvider() -> LPMProvider {
        LPMProvider(
            delegate: mockDelegate,
            session: mockSession,
            methodType: mockMethodType,
            apiClient: mockApiClient
        )
    }

    private func jsonData(_ object: [String: Any]) -> Data {
        try! JSONSerialization.data(withJSONObject: object)
    }

    private func lastRequestJSON() throws -> [String: Any] {
        let body = try XCTUnwrap(MockURLProtocol.lastRequestBody)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
    }
}
