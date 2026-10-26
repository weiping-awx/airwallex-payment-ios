//
//  PaymentContextTests.swift
//  AirwallexCoreSwiftTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexCoreSwift
import XCTest

final class PaymentContextTests: XCTestCase {
    override func setUp() {
        super.setUp()
        PaymentContext.resetConfigurationForTesting()
    }

    override func tearDown() {
        PaymentContext.resetConfigurationForTesting()
        super.tearDown()
    }

    func testResolvedBaseURLUsesMode() throws {
        try PaymentContext.configure(mode: .demo)
        XCTAssertEqual(paHost(), "https://api-demo.airwallex.com/")
        XCTAssertEqual(checkoutHost(), "https://checkout-demo.airwallex.com/")
        try PaymentContext.configure(mode: .staging)
        XCTAssertEqual(paHost(), "https://api-staging.airwallex.com/")
        try PaymentContext.configure(mode: .production)
        XCTAssertEqual(paHost(), "https://api.airwallex.com/")
        try PaymentContext.configure(mode: .preview)
        XCTAssertEqual(paHost(), "https://api.sandbox.airwallex.com/")
        XCTAssertEqual(checkoutHost(), "https://checkout.sandbox.airwallex.com/")
    }

    func testResolvedCheckoutBaseURLUsesCustomHost() throws {
        try PaymentContext.configure(mode: .staging, baseURL: URL(string: "https://example.test"))
        XCTAssertEqual(paHost(), "https://example.test/")
        XCTAssertEqual(checkoutHost(), "https://example.test/")
    }

    func testResolvedBaseURLPrefersCustomHost() throws {
        try PaymentContext.configure(mode: .production, baseURL: URL(string: "https://example.test"))
        XCTAssertEqual(paHost(), "https://example.test/")
    }

    func testConfigureReplacesValuesBeforeInitialization() throws {
        try PaymentContext.configure(mode: .demo)
        try PaymentContext.configure(mode: .staging, baseURL: URL(string: "https://example.test"))
        XCTAssertEqual(PaymentContext.mode, .staging)
        XCTAssertEqual(paHost(), "https://example.test/")
    }

    func testConfigureThrowsAfterInitialization() throws {
        _ = try PaymentContext(session: Session(paymentIntent: AWXPaymentIntent(), countryCode: "AU"))
        XCTAssertThrowsError(try PaymentContext.configure(mode: .demo)) { error in
            XCTAssertEqual(error as? PaymentContext.ConfigurationError, .alreadyInitialized)
        }
        XCTAssertEqual(PaymentContext.mode, .production)
    }

    func testEnsurePaymentIntentReturnsExistingIntentWithoutBindingIt() async throws {
        let intent = AWXPaymentIntent()
        intent.id = "intent_existing"
        intent.clientSecret = "existing-secret"
        let session = Session(paymentIntent: intent, countryCode: "AU")
        try PaymentContext.configure(mode: .demo)
        let tracker = ContextFakeTracker()
        let logger = AnalyticsLogger.shared
        logger.updateTracker(mode: .demo, tracker: tracker)
        logger.recordsWhileTesting = true
        let context = PaymentContext(session: session, apiClient: nil)

        let ensured = try await context.ensurePaymentIntent()
        XCTAssertEqual(ensured, intent)
        logger.logAction(withName: "after_ensure")
        XCTAssertNil(tracker.infoEvents[0].info["paymentIntentId"])
    }

    func testEnsurePaymentIntentCreatesAndBindsPaymentIntentId() async throws {
        let provider = MockPaymentIntentProvider(
            customerId: "customer",
            currency: "AUD",
            amount: NSDecimalNumber(value: 100)
        )
        let session = Session(paymentIntentProvider: provider, countryCode: "AU")
        try PaymentContext.configure(mode: .demo)
        let tracker = ContextFakeTracker()
        let logger = AnalyticsLogger.shared
        logger.updateTracker(mode: .demo, tracker: tracker)
        logger.recordsWhileTesting = true
        let context = PaymentContext(session: session, apiClient: nil)

        XCTAssertNil(session.paymentIntent)
        let intent = try await context.ensurePaymentIntent()
        XCTAssertEqual(intent.customerId, "customer")
        XCTAssertEqual(intent.currency, "AUD")
        XCTAssertEqual(intent.amount, NSDecimalNumber(value: 100))
        XCTAssertEqual(session.paymentIntent, intent)

        logger.logAction(withName: "after_create")
        XCTAssertEqual(tracker.infoEvents[0].info["paymentIntentId"] as? String, intent.id)

        let cached = try await context.ensurePaymentIntent()
        XCTAssertEqual(cached, intent)
        logger.logAction(withName: "after_cache")
        XCTAssertEqual(tracker.infoEvents[1].info["paymentIntentId"] as? String, intent.id)
    }

    func testEnsurePaymentIntentPropagatesProviderError() async {
        let session = Session(
            paymentIntentProvider: MockPaymentIntentProviderWithError(),
            countryCode: "AU"
        )
        do {
            let context = try PaymentContext(session: session)
            _ = try await context.ensurePaymentIntent()
            XCTFail("Should throw error when provider fails")
        } catch {
            XCTAssertNotNil(error)
        }
    }

    func testEnsurePaymentIntentRequiresIntentOrProvider() async {
        let session = Session(checkoutToken: "checkout-token", countryCode: "US")
        session.apply(makeCheckoutResponse(ipCountryCode: "AU", clientSecret: "pa-secret"))
        let context = PaymentContext(session: session, apiClient: nil)
        do {
            _ = try await context.ensurePaymentIntent()
            XCTFail("Should throw error when both intent and provider are nil")
        } catch let error as NSError {
            XCTAssertEqual(error.domain, AWXSDKErrorDomain)
            XCTAssertEqual(error.code, -1)
            XCTAssertEqual(
                error.userInfo[NSLocalizedDescriptionKey] as? String,
                "Payment intent not available. Either provide a payment intent or a provider."
            )
        }
    }

    func testCheckoutTokenInitBuildsSessionFromResponse() async throws {
        let mock = MockAPIClient()
        let response = makeCheckoutResponse(
            mode: .payment,
            amount: Decimal(string: "10"),
            currency: "AUD",
            ipCountryCode: "AU",
            clientSecret: "pa-secret",
            customerId: "cus_1"
        )
        mock.checkoutSessionRequest.handler = { token in
            XCTAssertEqual(token, "checkout-token")
            return response
        }

        let session = Session(checkoutToken: "checkout-token", countryCode: "US")
        let context = try await PaymentContext(checkoutSession: session, apiClient: mock)

        XCTAssertEqual(context.session.checkoutToken, "checkout-token")
        XCTAssertEqual(context.session.checkoutSession, response)
        XCTAssertEqual(context.session.currency, "AUD")
        XCTAssertEqual(context.session.amount, Decimal(string: "10"))
        XCTAssertEqual(context.session.customerId, "cus_1")
        XCTAssertEqual(context.session.countryCode, "AU")
        XCTAssertTrue(context.apiClient is MockAPIClient)
    }

    func testCheckoutTokenInitThrowsWhenRequestFails() async {
        let mock = MockAPIClient()
        mock.checkoutSessionRequest.handler = { _ in
            throw NSError(domain: AWXSDKErrorDomain, code: 401, userInfo: nil)
        }
        do {
            let session = Session(checkoutToken: "checkout-token", countryCode: "US")
            _ = try await PaymentContext(checkoutSession: session, apiClient: mock)
            XCTFail("Expected the checkout request to fail")
        } catch let error as NSError {
            XCTAssertEqual(error.domain, AWXSDKErrorDomain)
            XCTAssertEqual(error.code, 401)
        }
    }

    func testCheckoutSessionInitRejectsIntentSession() async {
        let mock = MockAPIClient()
        var requested = false
        mock.checkoutSessionRequest.handler = { _ in
            requested = true
            return self.makeCheckoutResponse()
        }
        let intent = AWXPaymentIntent()
        intent.clientSecret = "secret"
        let session = Session(paymentIntent: intent, countryCode: "AU")
        do {
            _ = try await PaymentContext(checkoutSession: session, apiClient: mock)
            XCTFail("Expected a non-checkout session to be rejected")
        } catch let error as Session.ValidationError {
            guard case .invalidCheckoutSession = error else {
                return XCTFail("Expected invalidCheckoutSession, got \(error)")
            }
            XCTAssertFalse(requested)
        } catch {
            XCTFail("Expected invalidCheckoutSession, got \(error)")
        }
    }

    private func paHost() -> String {
        PaymentContext.resolveHost(PaymentContext.mode.defaultBaseURL, override: PaymentContext.baseURL).absoluteString
    }

    private func checkoutHost() -> String {
        PaymentContext.resolveHost(PaymentContext.mode.checkoutBaseURL, override: PaymentContext.baseURL).absoluteString
    }

    private func makeCheckoutResponse(
        mode: RequestCheckoutResponse.Mode = .payment,
        amount: Decimal? = nil,
        currency: String? = nil,
        ipCountryCode: String? = nil,
        clientSecret: String? = nil,
        customerId: String? = nil
    ) -> RequestCheckoutResponse {
        RequestCheckoutResponse(
            sellerId: "seller",
            uiMode: "HOSTED",
            mode: mode,
            status: .requested,
            expiresAt: "2026-10-26T00:00:00Z",
            amount: amount,
            currency: currency,
            ipCountryCode: ipCountryCode,
            clientSecret: clientSecret,
            customerId: customerId,
            configuration: .init(),
            dataCollection: .init(
                billingAddress: false,
                name: false,
                email: false,
                phoneNumber: false,
                taxId: false
            )
        )
    }
}

private final class ContextFakeTracker: AnalyticsTracking {
    var extraCommonData: [String: Any] = [:]
    var infoEvents: [(name: String, info: [String: Any])] = []
    var errorEvents: [(name: String, info: [String: Any])] = []

    func info(eventName: String, extraInfo: [String: Any]) {
        infoEvents.append((eventName, extraInfo))
    }

    func error(eventName: String, extraInfo: [String: Any]) {
        errorEvents.append((eventName, extraInfo))
    }
}
