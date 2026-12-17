//
//  PaymentContextTests.swift
//  AirwallexCoreTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCore
import Foundation
import Testing
import UIKit

@Suite(.serialized)
struct PaymentContextTests {
    private let isolation = LoggingTestIsolation()

    init() {
        _ = isolation
        PaymentContext.resetConfigurationForTesting()
    }

    @Test func resolvedBaseURLUsesMode() throws {
        try PaymentContext.configure(mode: .staging)
        #expect(resolvedHost() == "https://checkout-staging.airwallex.com/")
        try PaymentContext.configure(mode: .production)
        #expect(resolvedHost() == "https://checkout.airwallex.com/")
        try PaymentContext.configure(mode: .preview)
        #expect(resolvedHost() == "https://checkout.sandbox.airwallex.com/")
    }

    @Test func contextRoutesAllCallsToTheCheckoutHost() throws {
        PaymentContext.resetConfigurationForTesting()
        try PaymentContext.configure(mode: .staging)
        let session = Session(checkoutToken: "jwt")
        let context = PaymentContext(session: session)
        let client = try #require(context.apiClient as? APIClient)

        let banks = GetAvailableBanksRequest(
            paymentMethodType: "ideal",
            isCheckoutSession: true
        )
        let bankRequest = try client.makeURLRequest(for: banks)
        #expect(bankRequest.url?.host == "checkout-staging.airwallex.com")

        let schema = GetPaymentMethodSchemaRequest(name: "card")
        let schemaRequest = try client.makeURLRequest(for: schema)
        #expect(schemaRequest.url?.host == "checkout-staging.airwallex.com")
    }

    @MainActor
    @Test func checkoutTokenInitializerCreatesCheckoutSession() {
        var options = ApplePayOptions(merchantIdentifier: "merchant.id")
        options.supportedNetworks = [.visa]
        let host = UIViewController()

        let context = PaymentContext(
            checkoutToken: "checkout-token",
            applePayOptions: options,
            hostViewController: host
        )

        #expect(context.session.isCheckoutSession)
        #expect(context.session.checkoutToken == "checkout-token")
        #expect(context.session.applePayOptions?.merchantIdentifier == "merchant.id")
        #expect(context.session.applePayOptions?.supportedNetworks == [.visa])
        #expect(context.hostViewController === host)
    }

    @Test func checkoutTokenInitializerUsesDefaultArguments() {
        let context = PaymentContext(checkoutToken: "checkout-token")

        #expect(context.session.isCheckoutSession)
        #expect(context.session.checkoutToken == "checkout-token")
        #expect(context.session.applePayOptions == nil)
    }

    @Test func resolvedCheckoutBaseURLUsesCustomHost() throws {
        try PaymentContext.configure(mode: .staging, baseURL: URL(string: "https://example.test"))
        #expect(resolvedHost() == "https://example.test/")
    }

    @Test func resolvedBaseURLPrefersCustomHost() throws {
        try PaymentContext.configure(mode: .production, baseURL: URL(string: "https://example.test"))
        #expect(resolvedHost() == "https://example.test/")
    }

    @Test func configureReplacesValuesBeforeInitialization() throws {
        try PaymentContext.configure(mode: .preview)
        try PaymentContext.configure(mode: .staging, baseURL: URL(string: "https://example.test"))
        #expect(PaymentContext.mode == .staging)
        #expect(resolvedHost() == "https://example.test/")
    }

    @Test func configureThrowsAfterInitialization() throws {
        _ = PaymentContext(
            session: Session(
                paymentIntent: PaymentIntent(id: "int_test", status: .requiresPaymentMethod),
                countryCode: "AU"
            )
        )
        let error = #expect(throws: AirwallexError.self) {
            try PaymentContext.configure(mode: .preview)
        }
        #expect(error?.code == .alreadyInitialized)
        #expect(PaymentContext.mode == .production)
    }

    @Test func initBindsSessionInfoAndEnsurePaymentIntentReturnsExistingIntent() async throws {
        let intent = PaymentIntent(
            id: "intent_existing",
            status: .requiresPaymentMethod,
            clientSecret: "existing-secret"
        )
        let session = Session(paymentIntent: intent, countryCode: "AU")
        try PaymentContext.configure(mode: .preview)
        let tracker = ContextFakeTracker()
        let logger = AnalyticsLogger.shared
        logger.updateTracker(mode: .preview, tracker: tracker)
        logger.recordsWhileTesting = true
        let context = PaymentContext(session: session, apiClient: nil)

        let ensured = try await context.ensurePaymentIntent()
        #expect(ensured == intent)
        context.analytics.log(action: .paymentLaunched)
        #expect(tracker.infoEvents[0].info["paymentIntentId"] as? String == "intent_existing")
        #expect(tracker.infoEvents[0].info["expressCheckout"] as? Bool == false)
        #expect(tracker.infoEvents[0].info["transactionMode"] as? String == "oneoff")
    }

    @Test func ensurePaymentIntentCreatesAndBindsPaymentIntentId() async throws {
        let provider = PaymentIntentProvider.mock(
            customerId: "customer",
            currency: "AUD",
            amount: 100
        )
        let session = Session(paymentIntentProvider: provider, countryCode: "AU")
        try PaymentContext.configure(mode: .preview)
        let tracker = ContextFakeTracker()
        let logger = AnalyticsLogger.shared
        logger.updateTracker(mode: .preview, tracker: tracker)
        logger.recordsWhileTesting = true
        let context = PaymentContext(session: session, apiClient: nil)

        #expect(session.paymentIntent == nil)
        let intent = try await context.ensurePaymentIntent()
        #expect(intent.customerId == "customer")
        #expect(intent.currency == "AUD")
        #expect(intent.amount == Decimal(100))
        #expect(session.paymentIntent == intent)

        context.analytics.log(action: .paymentLaunched)
        #expect(tracker.infoEvents[0].info["paymentIntentId"] as? String == intent.id)

        let cached = try await context.ensurePaymentIntent()
        #expect(cached == intent)
        context.analytics.log(action: .paymentSuccess)
        #expect(tracker.infoEvents[1].info["paymentIntentId"] as? String == intent.id)
    }

    @Test func concurrentContextsKeepIsolatedAnalyticsSessionInfo() throws {
        try PaymentContext.configure(mode: .preview)
        let tracker = ContextFakeTracker()
        let logger = AnalyticsLogger.shared
        logger.updateTracker(mode: .preview, tracker: tracker)
        logger.recordsWhileTesting = true

        let sessionA = Session(
            paymentIntent: PaymentIntent(id: "intent_A", status: .requiresPaymentMethod, clientSecret: "secret_A"),
            countryCode: "AU"
        )
        let contextA = PaymentContext(session: sessionA, apiClient: nil)
        contextA.analytics.bindSession(session: sessionA, extraInfo: [.launchType: "hpp"])
        contextA.analytics.log(action: .paymentLaunched)

        let sessionB = Session(
            paymentIntent: PaymentIntent(id: "intent_B", status: .requiresPaymentMethod, clientSecret: "secret_B"),
            countryCode: "AU"
        )
        let contextB = PaymentContext(session: sessionB, apiClient: nil)
        contextB.analytics.bindSession(session: sessionB, extraInfo: [.launchType: "api"])
        contextB.analytics.log(action: .paymentLaunched)

        contextA.analytics.log(action: .paymentSuccess)

        #expect(tracker.infoEvents.count == 3)
        #expect(tracker.infoEvents[0].info["paymentIntentId"] as? String == "intent_A")
        #expect(tracker.infoEvents[0].info["launchType"] as? String == "hpp")
        #expect(tracker.infoEvents[1].info["paymentIntentId"] as? String == "intent_B")
        #expect(tracker.infoEvents[1].info["launchType"] as? String == "api")
        #expect(tracker.infoEvents[2].info["paymentIntentId"] as? String == "intent_A")
        #expect(tracker.infoEvents[2].info["launchType"] as? String == "hpp")
    }

    @Test func ensurePaymentIntentPropagatesProviderError() async {
        let session = Session(
            paymentIntentProvider: .mockWithError(),
            countryCode: "AU"
        )
        let context = PaymentContext(session: session)
        let error = await #expect(throws: AirwallexError.self) {
            _ = try await context.ensurePaymentIntent()
        }
        #expect(error?.code == .intentCreationFailed)
        #expect(error?.underlyingError != nil)
    }

    @Test func ensurePaymentIntentThrowsOnCustomerIdMismatch() async {
        let provider = PaymentIntentProvider(
            amount: 100,
            currency: "AUD",
            customerId: "expected_customer"
        ) {
            PaymentIntent(
                id: "int_1",
                status: .requiresPaymentMethod,
                amount: 100,
                currency: "AUD",
                customerId: "other_customer",
                clientSecret: "secret"
            )
        }
        let session = Session(paymentIntentProvider: provider, countryCode: "AU")
        let context = PaymentContext(session: session)
        let error = await #expect(throws: AirwallexError.self) {
            _ = try await context.ensurePaymentIntent()
        }
        #expect(error?.code == .invalidPaymentIntent)
        #expect(session.paymentIntent == nil)
    }

    @Test func ensurePaymentIntentThrowsOnCurrencyMismatch() async {
        let provider = PaymentIntentProvider(
            amount: 100,
            currency: "AUD",
            customerId: "customer"
        ) {
            PaymentIntent(
                id: "int_1",
                status: .requiresPaymentMethod,
                amount: 100,
                currency: "USD",
                customerId: "customer",
                clientSecret: "secret"
            )
        }
        let session = Session(paymentIntentProvider: provider, countryCode: "AU")
        let context = PaymentContext(session: session)
        let error = await #expect(throws: AirwallexError.self) {
            _ = try await context.ensurePaymentIntent()
        }
        #expect(error?.code == .invalidPaymentIntent)
        #expect(session.paymentIntent == nil)
    }

    @Test func ensurePaymentIntentThrowsOnAmountMismatch() async {
        let provider = PaymentIntentProvider(
            amount: 100,
            currency: "AUD",
            customerId: "customer"
        ) {
            PaymentIntent(
                id: "int_1",
                status: .requiresPaymentMethod,
                amount: 50,
                currency: "AUD",
                customerId: "customer",
                clientSecret: "secret"
            )
        }
        let session = Session(paymentIntentProvider: provider, countryCode: "AU")
        let context = PaymentContext(session: session)
        let error = await #expect(throws: AirwallexError.self) {
            _ = try await context.ensurePaymentIntent()
        }
        #expect(error?.code == .invalidPaymentIntent)
        #expect(session.paymentIntent == nil)
    }

    @Test func ensurePaymentIntentThrowsOnTermsOfUseCurrencyMismatch() async {
        let provider = PaymentIntentProvider.mock(
            customerId: "customer",
            currency: "AUD",
            amount: 100
        )
        let session = Session(
            paymentIntentProvider: provider,
            countryCode: "AU",
            paymentConsentOptions: PaymentConsentOptions(
                nextTriggeredBy: .merchant,
                termsOfUse: TermsOfUse(paymentAmountType: .fixed, paymentCurrency: "USD")
            )
        )
        let context = PaymentContext(session: session)
        let error = await #expect(throws: AirwallexError.self) {
            _ = try await context.ensurePaymentIntent()
        }
        #expect(error?.code == .invalidSession)
        #expect(session.paymentIntent == nil)
    }

    @Test func ensurePaymentIntentRequiresIntentOrProvider() async throws {
        let session = Session(checkoutToken: "checkout-token")
        session.apply(makeCheckoutResponse(ipCountryCode: "AU", clientSecret: "pa-secret"))
        let context = PaymentContext(session: session, apiClient: nil)
        let error = await #expect(throws: AirwallexError.self) {
            try await context.ensurePaymentIntent()
        }
        #expect(error?.code == .invalidPaymentIntent)
        #expect((error as NSError?)?.domain == AirwallexError.errorDomain)
        #expect(error?.message == "Payment intent not available. Either provide a payment intent or a provider.")
    }

    @Test func ensureCheckoutSessionLoadsResponseOnce() async throws {
        let mock = MockAPIClient()
        let response = makeCheckoutResponse(
            mode: .payment,
            amount: Decimal(string: "10"),
            currency: "AUD",
            ipCountryCode: "AU",
            clientSecret: "pa-secret",
            customerId: "cus_1"
        )
        mock.checkoutSessionRequest.handler = { _ in response }

        let session = Session(checkoutToken: "checkout-token")
        let context = PaymentContext(session: session, apiClient: mock)
        let loaded = try await context.ensureCheckoutSession()

        #expect(loaded == response)
        #expect(context.session.checkoutToken == "checkout-token")
        #expect(context.session.checkoutSession == response)
        #expect(context.session.currency == "AUD")
        #expect(context.session.amount == Decimal(string: "10"))
        #expect(context.session.customerId == "cus_1")
        #expect(context.session.countryCode == "AU")
        #expect(context.apiClient is MockAPIClient)
        #expect(mock.checkoutSessionRequest.requests.count == 1)

        let cached = try await context.ensureCheckoutSession()
        #expect(cached == response)
        #expect(mock.checkoutSessionRequest.requests.count == 1)
    }

    @Test func ensureCheckoutSessionRejectsUnsupportedTypeAndMode() async throws {
        let mock = MockAPIClient()
        let response = makeCheckoutResponse(mode: .subscription, type: .billing)
        mock.checkoutSessionRequest.handler = { _ in response }
        let session = Session(checkoutToken: "checkout-token")
        let context = PaymentContext(session: session, apiClient: mock)
        let error = await #expect(throws: AirwallexError.self) {
            try await context.ensureCheckoutSession()
        }
        #expect(error?.code == .invalidCheckoutSession)
        #expect(error?.message == "Checkout type BILLING and mode SUBSCRIPTION is not currently supported by this SDK")
        #expect(session.checkoutSession == nil)
    }

    @Test func ensureCheckoutSessionThrowsWhenRequestFails() async {
        let mock = MockAPIClient()
        mock.checkoutSessionRequest.handler = { _ in
            throw AirwallexError(
                code: .apiError,
                message: "Unauthorized",
                apiDetails: .init(
                    requestName: "request_checkout_session",
                    statusCode: 401,
                    code: "authentication_failed",
                    message: "Unauthorized"
                )
            )
        }
        let session = Session(checkoutToken: "checkout-token")
        let context = PaymentContext(session: session, apiClient: mock)
        let error = await #expect(throws: AirwallexError.self) {
            try await context.ensureCheckoutSession()
        }
        #expect(error?.code == .apiError)
        #expect(error?.apiDetails?.statusCode == 401)
        #expect(session.checkoutSession == nil)
    }

    @Test func ensureCheckoutSessionRejectsIntentSession() async throws {
        let mock = MockAPIClient()
        let response = makeCheckoutResponse()
        mock.checkoutSessionRequest.handler = { _ in response }
        let intent = PaymentIntent(id: "int_test", status: .requiresPaymentMethod, clientSecret: "secret")
        let session = Session(paymentIntent: intent, countryCode: "AU")
        let context = PaymentContext(session: session, apiClient: mock)
        let error = await #expect(throws: AirwallexError.self) {
            try await context.ensureCheckoutSession()
        }
        #expect(error?.code == .invalidCheckoutSession)
        #expect(error?.message == "Checkout token required")
        #expect(mock.checkoutSessionRequest.requests.isEmpty)
        #expect(session.checkoutSession == nil)
    }

    @Test func refreshCheckoutSessionRequestsFirstThenRetrievesAndPreservesSecretAndCountry() async throws {
        let mock = MockAPIClient()
        let initialResponse = makeCheckoutResponse(
            mode: .payment,
            amount: Decimal(string: "10"),
            currency: "AUD",
            ipCountryCode: "AU",
            clientSecret: "pa-secret",
            customerId: "cus_1"
        )
        let retrievedResponse = makeCheckoutResponse(
            mode: .payment,
            amount: Decimal(string: "20"),
            currency: "AUD",
            ipCountryCode: nil,
            clientSecret: nil,
            customerId: "cus_1"
        )
        mock.checkoutSessionRequest.handler = { _ in initialResponse }
        mock.checkoutSessionRetrieve.handler = { _ in retrievedResponse }

        let session = Session(checkoutToken: "checkout-token")
        let context = PaymentContext(session: session, apiClient: mock)

        let first = try await context.refreshCheckoutSession()
        #expect(first == initialResponse)
        #expect(mock.checkoutSessionRequest.requests.count == 1)
        #expect(mock.checkoutSessionRetrieve.requests.isEmpty)
        #expect(session.clientSecret == "pa-secret")
        #expect(session.countryCode == "AU")

        let second = try await context.refreshCheckoutSession()
        #expect(second == retrievedResponse)
        #expect(mock.checkoutSessionRequest.requests.count == 1)
        #expect(mock.checkoutSessionRetrieve.requests.count == 1)
        #expect(session.checkoutSession == retrievedResponse)
        #expect(session.amount == Decimal(string: "20"))
        #expect(session.clientSecret == "pa-secret")
        #expect(session.countryCode == "AU")
    }

    @Test func refreshCheckoutSessionKeepsPreviousSessionWhenRetrieveFailsOrIsUnsupported() async throws {
        let mock = MockAPIClient()
        let initialResponse = makeCheckoutResponse(
            mode: .payment,
            amount: Decimal(string: "10"),
            currency: "AUD",
            ipCountryCode: "AU",
            clientSecret: "pa-secret"
        )
        mock.checkoutSessionRequest.handler = { _ in initialResponse }
        mock.checkoutSessionRetrieve.handler = { _ in
            throw AirwallexError(code: .networkError, message: "Offline")
        }

        let session = Session(checkoutToken: "checkout-token")
        let context = PaymentContext(session: session, apiClient: mock)
        _ = try await context.refreshCheckoutSession()

        let networkError = await #expect(throws: AirwallexError.self) {
            try await context.refreshCheckoutSession()
        }
        #expect(networkError?.code == .networkError)
        #expect(session.checkoutSession == initialResponse)

        mock.checkoutSessionRetrieve.handler = { _ in
            makeCheckoutResponse(mode: .subscription, type: .billing)
        }
        let unsupportedError = await #expect(throws: AirwallexError.self) {
            try await context.refreshCheckoutSession()
        }
        #expect(unsupportedError?.code == .invalidCheckoutSession)
        #expect(session.checkoutSession == initialResponse)
    }

    @Test func refreshCheckoutSessionRejectsIntentSession() async {
        let mock = MockAPIClient()
        let intent = PaymentIntent(id: "int_test", status: .requiresPaymentMethod, clientSecret: "secret")
        let session = Session(paymentIntent: intent, countryCode: "AU")
        let context = PaymentContext(session: session, apiClient: mock)

        let error = await #expect(throws: AirwallexError.self) {
            try await context.refreshCheckoutSession()
        }
        #expect(error?.code == .invalidCheckoutSession)
        #expect(error?.message == "Checkout token required")
        #expect(mock.checkoutSessionRequest.requests.isEmpty)
        #expect(mock.checkoutSessionRetrieve.requests.isEmpty)
    }

    @Test func initBindsCheckoutSessionIdAndOmitsExpressCheckout() throws {
        try PaymentContext.configure(mode: .preview)
        let tracker = ContextFakeTracker()
        let logger = AnalyticsLogger.shared
        logger.updateTracker(mode: .preview, tracker: tracker)
        logger.recordsWhileTesting = true

        let session = Session(checkoutToken: makeJWT(payload: ["resource_id": "seller_1:bco_init"]))
        let context = PaymentContext(session: session, apiClient: nil)
        context.analytics.log(action: .paymentLaunched)

        #expect(tracker.infoEvents.count == 1)
        #expect(tracker.infoEvents[0].info["checkoutSessionId"] as? String == "bco_init")
        #expect(tracker.infoEvents[0].info["transactionMode"] == nil)
        #expect(tracker.infoEvents[0].info["expressCheckout"] == nil)
        #expect(tracker.infoEvents[0].info["paymentIntentId"] == nil)
    }

    @Test func refreshCheckoutSessionUpdatesPaymentIntentIdTransactionModeAndLayoutInAnalytics() async throws {
        try PaymentContext.configure(mode: .preview)
        let tracker = ContextFakeTracker()
        let logger = AnalyticsLogger.shared
        logger.updateTracker(mode: .preview, tracker: tracker)
        logger.recordsWhileTesting = true

        let mock = MockAPIClient()
        mock.checkoutSessionRequest.handler = { _ in
            makeCheckoutResponse(
                mode: .setup,
                amount: Decimal(string: "10"),
                currency: "AUD",
                ipCountryCode: "AU",
                clientSecret: "pa-secret",
                customerId: "cus_1",
                paymentIntent: PaymentIntent(id: "int_from_refresh", status: .requiresPaymentMethod),
                uiOptions: .init(layout: .init(type: .accordion))
            )
        }

        let session = Session(checkoutToken: makeJWT(payload: ["resource_id": "seller_1:bco_refresh"]))
        let context = PaymentContext(session: session, apiClient: mock)
        context.analytics.bindSessionFields([.launchType: "hpp"])

        _ = try await context.refreshCheckoutSession()
        context.analytics.log(action: .paymentLaunched)

        #expect(tracker.infoEvents.count == 1)
        #expect(tracker.infoEvents[0].info["checkoutSessionId"] as? String == "bco_refresh")
        #expect(tracker.infoEvents[0].info["paymentIntentId"] as? String == "int_from_refresh")
        #expect(tracker.infoEvents[0].info["transactionMode"] as? String == "recurring")
        #expect(tracker.infoEvents[0].info["layout"] as? String == "accordion")
        #expect(tracker.infoEvents[0].info["launchType"] as? String == "hpp")
        #expect(tracker.infoEvents[0].info["expressCheckout"] == nil)
    }

    @Test func refreshCheckoutSessionOmitsLayoutWhenUIOptionsLayoutIsAbsent() async throws {
        try PaymentContext.configure(mode: .preview)
        let tracker = ContextFakeTracker()
        let logger = AnalyticsLogger.shared
        logger.updateTracker(mode: .preview, tracker: tracker)
        logger.recordsWhileTesting = true

        let mock = MockAPIClient()
        mock.checkoutSessionRequest.handler = { _ in
            makeCheckoutResponse(
                mode: .payment,
                amount: Decimal(string: "10"),
                currency: "AUD",
                ipCountryCode: "AU",
                clientSecret: "pa-secret"
            )
        }

        let session = Session(checkoutToken: makeJWT(payload: ["resource_id": "seller_1:bco_no_layout"]))
        let context = PaymentContext(session: session, apiClient: mock)

        _ = try await context.refreshCheckoutSession()
        context.analytics.log(action: .paymentLaunched)

        #expect(tracker.infoEvents.count == 1)
        #expect(tracker.infoEvents[0].info["checkoutSessionId"] as? String == "bco_no_layout")
        #expect(tracker.infoEvents[0].info["transactionMode"] as? String == "oneoff")
        #expect(tracker.infoEvents[0].info["layout"] == nil)
    }

    @Test func confirmCheckoutSessionAppliesResponseAndUpdatesPaymentIntentIdInAnalytics() async throws {
        try PaymentContext.configure(mode: .preview)
        let tracker = ContextFakeTracker()
        let logger = AnalyticsLogger.shared
        logger.updateTracker(mode: .preview, tracker: tracker)
        logger.recordsWhileTesting = true

        let confirmResponse = ConfirmCheckoutResponse(
            amount: 50,
            currency: "AUD",
            status: .completed,
            paymentStatus: .paid,
            paymentIntent: PaymentIntent(id: "int_from_confirm", status: .succeeded)
        )
        let mock = MockAPIClient()
        mock.confirmCheckoutSession.handler = { _ in confirmResponse }

        let session = Session(checkoutToken: makeJWT(payload: ["resource_id": "seller_1:bco_confirm"]))
        let context = PaymentContext(session: session, apiClient: mock)

        let returned = try await context.confirmCheckoutSession(ConfirmPaymentRequest(target: .checkoutSession))
        #expect(returned == confirmResponse)
        #expect(session.confirmedCheckout == confirmResponse)
        #expect(session.paymentIntentId == "int_from_confirm")

        context.analytics.log(action: .paymentSuccess)
        #expect(tracker.infoEvents.count == 1)
        #expect(tracker.infoEvents[0].info["checkoutSessionId"] as? String == "bco_confirm")
        #expect(tracker.infoEvents[0].info["paymentIntentId"] as? String == "int_from_confirm")
        #expect(tracker.infoEvents[0].info["expressCheckout"] == nil)
    }

    private func makeJWT(payload: [String: Any]) -> String {
        let data = try! JSONSerialization.data(withJSONObject: payload)
        let encoded = data
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return "eyJhbGciOiJIUzI1NiJ9.\(encoded).signature"
    }

    private func resolvedHost() -> String {
        PaymentContext.resolveHost(PaymentContext.mode.defaultBaseURL, override: PaymentContext.baseURL).absoluteString
    }

    private func makeCheckoutResponse(
        mode: CheckoutSessionResponse.Mode = .payment,
        type: CheckoutSessionResponse.CheckoutType = .payment,
        amount: Decimal? = nil,
        currency: String? = nil,
        ipCountryCode: String? = nil,
        clientSecret: String? = nil,
        customerId: String? = nil,
        paymentIntent: PaymentIntent? = nil,
        uiOptions: CheckoutSessionResponse.UIOptions? = nil
    ) -> CheckoutSessionResponse {
        CheckoutSessionResponse(
            sellerId: "seller",
            mode: mode,
            status: .requested,
            expiresAt: "2026-10-26T00:00:00Z",
            configuration: .init(),
            dataCollection: .init(
                billingAddress: false,
                name: false,
                email: false,
                phoneNumber: false,
                taxId: false
            ),
            type: type,
            amount: amount,
            currency: currency,
            ipCountryCode: ipCountryCode,
            clientSecret: clientSecret,
            customerId: customerId,
            uiOptions: uiOptions,
            paymentIntent: paymentIntent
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
