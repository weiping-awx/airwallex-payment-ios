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
        try PaymentContext.configure(mode: .demoMode)
        XCTAssertEqual(PaymentContext.resolvedBaseURL.absoluteString, "https://api-demo.airwallex.com/")
        try PaymentContext.configure(mode: .stagingMode)
        XCTAssertEqual(PaymentContext.resolvedBaseURL.absoluteString, "https://api-staging.airwallex.com/")
        try PaymentContext.configure(mode: .productionMode)
        XCTAssertEqual(PaymentContext.resolvedBaseURL.absoluteString, "https://api.airwallex.com/")
        try PaymentContext.configure(mode: .previewMode)
        XCTAssertEqual(PaymentContext.resolvedBaseURL.absoluteString, "https://api.sandbox.airwallex.com/")
    }

    func testResolvedBaseURLPrefersCustomHost() throws {
        try PaymentContext.configure(mode: .productionMode, baseURL: URL(string: "https://example.test"))
        XCTAssertEqual(PaymentContext.resolvedBaseURL.absoluteString, "https://example.test/")
    }

    func testConfigureReplacesValuesBeforeInitialization() throws {
        try PaymentContext.configure(mode: .demoMode)
        try PaymentContext.configure(mode: .stagingMode, baseURL: URL(string: "https://example.test"))
        XCTAssertEqual(PaymentContext.mode, .stagingMode)
        XCTAssertEqual(PaymentContext.resolvedBaseURL.absoluteString, "https://example.test/")
    }

    func testConfigureThrowsAfterInitialization() throws {
        _ = PaymentContext(session: Session(paymentIntent: AWXPaymentIntent(), countryCode: "AU"))
        XCTAssertThrowsError(try PaymentContext.configure(mode: .demoMode)) { error in
            XCTAssertEqual(error as? PaymentContext.ConfigurationError, .alreadyInitialized)
        }
        XCTAssertEqual(PaymentContext.mode, .productionMode)
    }

    func testEnsurePaymentIntentReturnsExistingIntentWithoutBindingIt() async throws {
        let intent = AWXPaymentIntent()
        intent.id = "intent_existing"
        intent.clientSecret = "existing-secret"
        let session = Session(paymentIntent: intent, countryCode: "AU")
        try PaymentContext.configure(mode: .demoMode)
        let tracker = ContextFakeTracker()
        let logger = AnalyticsLogger.shared
        logger.updateTracker(mode: .demoMode, tracker: tracker)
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
        try PaymentContext.configure(mode: .demoMode)
        let tracker = ContextFakeTracker()
        let logger = AnalyticsLogger.shared
        logger.updateTracker(mode: .demoMode, tracker: tracker)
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
        let context = PaymentContext(session: session)
        do {
            _ = try await context.ensurePaymentIntent()
            XCTFail("Should throw error when provider fails")
        } catch {
            XCTAssertNotNil(error)
        }
    }

    func testEnsurePaymentIntentRequiresIntentOrProvider() async {
        let session = Session(checkoutToken: "checkout-token", countryCode: "AU")
        let context = PaymentContext(session: session)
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
