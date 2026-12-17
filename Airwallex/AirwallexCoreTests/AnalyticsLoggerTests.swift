//
//  AnalyticsLoggerTests.swift
//  AirwallexCoreTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirTracker
@testable import AirwallexCore
import Foundation
import Testing

@Suite(.serialized)
struct AnalyticsLoggerTests {
    private let isolation = LoggingTestIsolation()
    private let tracker: FakeTracker
    private let logger: AnalyticsLogger
    private let analytics = AnalyticsSession()

    init() {
        _ = isolation
        let tracker = FakeTracker()
        let logger = AnalyticsLogger.shared
        logger.updateTracker(mode: .production, tracker: tracker)
        logger.recordsWhileTesting = true
        self.tracker = tracker
        self.logger = logger
        PaymentContext.resetConfigurationForTesting()
    }

    @Test func recordSkipsEventsWhenAnalyticsIsDisabled() throws {
        defer { PaymentContext.resetConfigurationForTesting() }
        try PaymentContext.configure(mode: .production, isAnalyticsEnabled: false)
        AnalyticsSession.log(pageView: .paymentMethodList)
        #expect(tracker.infoEvents.isEmpty)
        #expect(tracker.errorEvents.isEmpty)
    }

    @Test func recordSkipsEventsWhileRunningTests() {
        logger.recordsWhileTesting = false
        AnalyticsSession.log(pageView: .paymentMethodList)
        #expect(tracker.infoEvents.isEmpty)
        #expect(tracker.errorEvents.isEmpty)
    }

    @Test func initializeCopiesMerchantAppInfo() {
        let bundle = Bundle.main
        var expected: [String: Any] = ["framework": "native"]
        let merchantAppName = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
        if let merchantAppName, !merchantAppName.isEmpty {
            expected["merchantAppName"] = merchantAppName
        }
        if let merchantAppVersion = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
           !merchantAppVersion.isEmpty {
            expected["merchantAppVersion"] = merchantAppVersion
        }
        expectInfo(tracker.extraCommonData, equals: expected)
    }

    @Test func updateTrackerUsesTheMode() {
        AnalyticsLogger.shared.updateTracker(mode: .preview)
        #expect(AnalyticsLogger.shared.trackerEnvironment() == .preview)
    }

    @Test func updateTrackerKeepsTheTrackerAndSessionInfoWhenTheModeIsUnchanged() {
        analytics.bindSessionFields([.paymentIntentId: "intent_old"])
        analytics.log(action: .paymentLaunched)
        AnalyticsLogger.shared.updateTracker(mode: .production)
        analytics.log(action: .paymentSuccess)
        #expect(tracker.infoEvents.map(\.name) == ["payment_launched", "payment_success"])
        #expect(tracker.infoEvents[0].info["paymentIntentId"] as? String == "intent_old")
        #expect(tracker.infoEvents[1].info["paymentIntentId"] as? String == "intent_old")
    }

    @Test func setAccountIDMergesIntoCommonData() {
        let accountID = "5a1d6022-2fbb-4a5e-a428-d3ae8a26a123"
        logger.setAccountID(accountID)

        #expect(tracker.extraCommonData["accountId"] as? String == accountID)
        #expect(tracker.extraCommonData["framework"] as? String == "native")
    }

    @Test func setAccountIDIgnoresAnEmptyID() {
        logger.setAccountID("")
        #expect(tracker.extraCommonData["accountId"] == nil)
    }

    @Test func bindExtraCommonDataMergesIntoCommonData() {
        logger.bindExtraCommonData(["framework": "react_native", "pluginVersion": "1.2.3"])
        #expect(tracker.extraCommonData["framework"] as? String == "react_native")
        #expect(tracker.extraCommonData["pluginVersion"] as? String == "1.2.3")
    }

    @Test func logPageView() {
        AnalyticsSession.log(pageView: .wechatRedirect)
        expectInfo(tracker.infoEvents[0].info, equals: ["eventType": "page_view"])
        #expect(tracker.infoEvents[0].name == "wechat_redirect")

        AnalyticsSession.log(pageView: .paymentRedirect, extraInfo: [.url: "https://example.com"])
        #expect(tracker.infoEvents[1].name == "payment_redirect")
        expectInfo(
            tracker.infoEvents[1].info,
            equals: ["url": "https://example.com", "eventType": "page_view"]
        )
    }

    @Test func logPaymentView() {
        analytics.log(paymentMethodView: .card)
        #expect(tracker.infoEvents[0].name == PaymentMethodKeys.card)
        expectInfo(tracker.infoEvents[0].info, equals: ["eventType": "payment_method_view"])

        analytics.log(
            paymentMethodView: AnalyticEvent.PaymentMethodView(rawValue: "ideal"),
            extraInfo: [.bankName: "ABC"]
        )
        #expect(tracker.infoEvents[1].name == "ideal")
        expectInfo(
            tracker.infoEvents[1].info,
            equals: ["bankName": "ABC", "eventType": "payment_method_view"]
        )
    }

    @Test func logError() {
        let error = AirwallexError(code: .invalidCard, message: "something")
        AnalyticsSession.log(
            error: error,
            extraInfo: [.paymentMethod: PaymentMethodKeys.card]
        )

        #expect(tracker.errorEvents[0].name == "invalid_card")
        expectInfo(
            tracker.errorEvents[0].info,
            equals: [
                "message": "something",
                "paymentMethod": PaymentMethodKeys.card
            ]
        )

        AnalyticsSession.log(
            error: AirwallexError(
                code: .invalidPaymentMethod,
                message: "bad bank",
                additionalInfo: [.bankName: "ABC"]
            )
        )
        #expect(tracker.errorEvents[1].name == "invalid_payment_method")
        expectInfo(
            tracker.errorEvents[1].info,
            equals: [
                "message": "bad bank",
                "bankName": "ABC"
            ]
        )

        let underlying = NSError(domain: "TestDomain", code: 42, userInfo: [NSLocalizedDescriptionKey: "sensitive_underlying_detail"])
        AnalyticsSession.log(
            error: AirwallexError(
                code: .decodingError,
                message: "decode failed",
                underlyingError: underlying
            )
        )
        #expect(tracker.errorEvents[2].name == "decoding_error")
        expectInfo(
            tracker.errorEvents[2].info,
            equals: [
                "message": "decode failed",
                "underlyingError": "TestDomain(42)"
            ]
        )
    }

    @Test func logErrorWithAPIDetails() {
        let errorWithTrace = AirwallexError(
            code: .apiError,
            message: "abc",
            apiDetails: AirwallexError.APIDetails(
                requestName: "confirm_payment",
                statusCode: 400,
                code: "invalid_key",
                message: "abc",
                requestId: "123456",
                traceId: "trace_789",
                url: URL(string: "http://airwallex.com")
            )
        )
        AnalyticsSession.log(error: errorWithTrace)
        #expect(tracker.errorEvents[0].name == "confirm_payment")
        expectInfo(
            tracker.errorEvents[0].info,
            equals: [
                "message": "abc",
                "code": "invalid_key",
                "eventType": "pa_api_request",
                "url": "http://airwallex.com",
                "requestId": "123456",
                "traceId": "trace_789"
            ]
        )

        let errorFallbackStatusCode = AirwallexError(
            code: .apiError,
            message: "server error",
            apiDetails: AirwallexError.APIDetails(
                requestName: "confirm_payment",
                statusCode: 500,
                code: "",
                message: nil,
                url: URL(string: "http://airwallex.com")
            )
        )
        AnalyticsSession.log(error: errorFallbackStatusCode)
        #expect(tracker.errorEvents[1].name == "confirm_payment")
        expectInfo(
            tracker.errorEvents[1].info,
            equals: [
                "eventType": "pa_api_request",
                "code": "500",
                "url": "http://airwallex.com",
                "message": "server error"
            ]
        )

        let errorFallbackEventName = AirwallexError(
            code: .apiError,
            message: "declined",
            apiDetails: AirwallexError.APIDetails(requestName: "", statusCode: 402, code: "card_declined")
        )
        AnalyticsSession.log(
            error: errorFallbackEventName,
            extraInfo: [.paymentMethod: PaymentMethodKeys.card]
        )
        #expect(tracker.errorEvents[2].name == "api_error")
        expectInfo(
            tracker.errorEvents[2].info,
            equals: [
                "eventType": "pa_api_request",
                "code": "card_declined",
                "message": "declined",
                "paymentMethod": PaymentMethodKeys.card
            ]
        )
    }

    @Test func logAction() {
        analytics.log(action: .selectPayment)
        #expect(tracker.infoEvents[0].name == "select_payment")
        expectInfo(tracker.infoEvents[0].info, equals: ["eventType": "action"])

        analytics.log(action: .selectPayment, extraInfo: [.paymentMethod: PaymentMethodKeys.card])
        expectInfo(
            tracker.infoEvents[1].info,
            equals: ["eventType": "action", "paymentMethod": PaymentMethodKeys.card]
        )
    }

    @Test func bindSessionFields() {
        analytics.bindSessionFields([
            .paymentIntentId: "test_intent_id",
            .launchType: "dropin",
            .layout: "tab",
            .transactionMode: "oneoff"
        ])
        analytics.log(action: .paymentLaunched)
        expectInfo(
            tracker.infoEvents[0].info,
            equals: [
                "eventType": "action",
                "paymentIntentId": "test_intent_id",
                "launchType": "dropin",
                "layout": "tab",
                "transactionMode": "oneoff"
            ]
        )
    }

    @Test func bindSessionWithNilPaymentIntentId() {
        analytics.bindSessionFields([.launchType: "component"])
        analytics.log(action: .paymentLaunched)
        expectInfo(
            tracker.infoEvents[0].info,
            equals: ["eventType": "action", "launchType": "component"]
        )
    }

    @Test func logPageViewWithBoundSession() {
        analytics.bindSessionFields([.paymentIntentId: "intent_123", .expressCheckout: true])
        analytics.log(pageView: .paymentMethodList)
        expectInfo(
            tracker.infoEvents[0].info,
            equals: [
                "eventType": "page_view",
                "paymentIntentId": "intent_123",
                "expressCheckout": true
            ]
        )
    }

    @Test func logPaymentMethodViewWithBoundSession() {
        analytics.bindSessionFields([.paymentIntentId: "intent_456", .layout: "accordion"])
        analytics.log(paymentMethodView: .card)
        expectInfo(
            tracker.infoEvents[0].info,
            equals: [
                "eventType": "payment_method_view",
                "paymentIntentId": "intent_456",
                "layout": "accordion"
            ]
        )
    }

    @Test func logErrorWithBoundSession() {
        analytics.bindSessionFields([.paymentIntentId: "intent_789", .transactionMode: "recurring"])
        let error = AirwallexError(code: .invalidCard, message: "Test error")
        analytics.log(error: error)

        let info = tracker.errorEvents[0].info
        #expect(tracker.errorEvents[0].name == "invalid_card")
        #expect(info["paymentIntentId"] as? String == "intent_789")
        #expect(info["transactionMode"] as? String == "recurring")
        #expect(info["code"] == nil)
        #expect(info["message"] as? String == "Test error")
    }

    @Test func logWithoutBoundSession() {
        analytics.log(action: .paymentLaunched)
        expectInfo(tracker.infoEvents[0].info, equals: ["eventType": "action"])
    }

    @Test func trackerEnvironment() {
        let logger = AnalyticsLogger.shared
        logger.updateTracker(mode: .preview, tracker: FakeTracker())
        #expect(logger.trackerEnvironment() == .preview)
        logger.updateTracker(mode: .staging, tracker: FakeTracker())
        #expect(logger.trackerEnvironment() == .staging)
        logger.updateTracker(mode: .production, tracker: FakeTracker())
        #expect(logger.trackerEnvironment() == .prod)
        logger.updateTracker(mode: .preview, tracker: FakeTracker())
        #expect(logger.trackerEnvironment() == .preview)
    }

    @Test func bindSessionFieldsMergesKeys() {
        analytics.bindSessionFields([
            .paymentIntentId: "intent_123",
            .launchType: "dropin",
            .layout: "tab"
        ])
        analytics.log(action: .paymentLaunched)
        expectInfo(
            tracker.infoEvents[0].info,
            equals: [
                "eventType": "action",
                "paymentIntentId": "intent_123",
                "launchType": "dropin",
                "layout": "tab"
            ]
        )

        analytics.bindSessionFields([.launchType: "component", .paymentIntentId: "intent_created"])
        analytics.log(action: .paymentSuccess)
        expectInfo(
            tracker.infoEvents[1].info,
            equals: [
                "eventType": "action",
                "paymentIntentId": "intent_created",
                "launchType": "component",
                "layout": "tab"
            ]
        )
    }

    @Test func isolatesSessionInfoAcrossAnalyticsSessions() {
        let sessionA = AnalyticsSession()
        let sessionB = AnalyticsSession()

        sessionA.bindSessionFields([.paymentIntentId: "intent_A", .launchType: "hpp"])
        sessionB.bindSessionFields([.paymentIntentId: "intent_B", .launchType: "api"])

        sessionA.log(action: .paymentLaunched)
        sessionB.log(action: .paymentLaunched)
        sessionA.log(action: .paymentSuccess)

        expectInfo(
            tracker.infoEvents[0].info,
            equals: ["eventType": "action", "paymentIntentId": "intent_A", "launchType": "hpp"]
        )
        expectInfo(
            tracker.infoEvents[1].info,
            equals: ["eventType": "action", "paymentIntentId": "intent_B", "launchType": "api"]
        )
        expectInfo(
            tracker.infoEvents[2].info,
            equals: ["eventType": "action", "paymentIntentId": "intent_A", "launchType": "hpp"]
        )
    }

    // MARK: - buildSessionLevelInfo & bindSession

    @Test func buildSessionLevelInfoWithDefaults() {
        let session = makeOneOffSession()
        let info = AnalyticsSession.buildSessionLevelInfo(session: session, extraInfo: nil)

        expectFields(
            info,
            equals: [
                .expressCheckout: false,
                .transactionMode: "oneoff",
                .paymentIntentId: "int_test"
            ]
        )
    }

    @Test func buildSessionLevelInfoWithRecurringSession() {
        let session = makeRecurringSession()
        let info = AnalyticsSession.buildSessionLevelInfo(session: session, extraInfo: nil)

        #expect(info[.expressCheckout] as? Bool == false)
        #expect(info[.transactionMode] as? String == "recurring")
    }

    @Test func buildSessionLevelInfoWithRecurringWithAmount() {
        let session = makeRecurringSession(amount: 100)
        let info = AnalyticsSession.buildSessionLevelInfo(session: session, extraInfo: nil)

        #expect(info[.transactionMode] as? String == "recurring")
    }

    @Test func buildSessionLevelInfoWithExtraInfo() {
        let session = makeOneOffSession()
        let extraInfo: [AnalyticEvent.Fields: Any] = [
            .launchType: "dropin",
            .paymentMethod: PaymentMethodKeys.card
        ]

        let info = AnalyticsSession.buildSessionLevelInfo(session: session, extraInfo: extraInfo)

        expectFields(
            info,
            equals: [
                .expressCheckout: false,
                .transactionMode: "oneoff",
                .launchType: "dropin",
                .paymentMethod: PaymentMethodKeys.card,
                .paymentIntentId: "int_test"
            ]
        )
    }

    @Test func buildSessionLevelInfoExtraInfoOverridesDefaults() {
        let session = makeOneOffSession()
        let extraInfo: [AnalyticEvent.Fields: Any] = [
            .layout: "tab",
            .expressCheckout: true
        ]

        let info = AnalyticsSession.buildSessionLevelInfo(session: session, extraInfo: extraInfo)

        expectFields(
            info,
            equals: [
                .layout: "tab",
                .expressCheckout: true,
                .transactionMode: "oneoff",
                .paymentIntentId: "int_test"
            ]
        )
    }

    @Test func bindSessionAppliesSessionFieldsToSubsequentEvents() {
        let session = makeOneOffSession()
        analytics.bindSession(session: session, extraInfo: [.launchType: "dropin"])
        analytics.log(action: .paymentLaunched)

        expectInfo(
            tracker.infoEvents[0].info,
            equals: [
                "eventType": "action",
                "expressCheckout": false,
                "transactionMode": "oneoff",
                "paymentIntentId": "int_test",
                "launchType": "dropin"
            ]
        )
    }

    @Test func buildSessionLevelInfoWithCheckoutSessionIncludesCheckoutSessionIdAndOmitsExpressCheckout() {
        let token = makeJWT(payload: ["resource_id": "seller_1:bco_123"])
        let session = Session(checkoutToken: token)

        let initialInfo = AnalyticsSession.buildSessionLevelInfo(session: session, extraInfo: nil)
        expectFields(
            initialInfo,
            equals: [
                .checkoutSessionId: "bco_123"
            ]
        )
        #expect(initialInfo[.expressCheckout] == nil)
        #expect(initialInfo[.transactionMode] == nil)

        session.apply(
            CheckoutSessionResponse(
                sellerId: "seller_1",
                mode: .setup,
                status: .requested,
                expiresAt: "2026-12-31T23:59:59Z",
                configuration: .init(),
                dataCollection: .init(),
                customerId: "cus_1",
                paymentIntent: PaymentIntent(id: "int_cs", status: .requiresPaymentMethod)
            )
        )
        let loadedInfo = AnalyticsSession.buildSessionLevelInfo(session: session, extraInfo: [.launchType: "hpp"])
        expectFields(
            loadedInfo,
            equals: [
                .transactionMode: "recurring",
                .checkoutSessionId: "bco_123",
                .paymentIntentId: "int_cs",
                .launchType: "hpp"
            ]
        )
        #expect(loadedInfo[.expressCheckout] == nil)
        #expect(loadedInfo[.layout] == nil)
    }

    @Test func buildSessionLevelInfoWithCheckoutSessionLayout() {
        let token = makeJWT(payload: ["resource_id": "seller_1:bco_layout"])
        let session = Session(checkoutToken: token)

        session.apply(
            CheckoutSessionResponse(
                sellerId: "seller_1",
                mode: .payment,
                status: .requested,
                expiresAt: "2026-12-31T23:59:59Z",
                configuration: .init(),
                dataCollection: .init(),
                uiOptions: .init(layout: .init(type: .accordion))
            )
        )
        let accordionInfo = AnalyticsSession.buildSessionLevelInfo(session: session, extraInfo: nil)
        #expect(accordionInfo[.layout] as? String == "accordion")

        session.apply(
            CheckoutSessionResponse(
                sellerId: "seller_1",
                mode: .payment,
                status: .requested,
                expiresAt: "2026-12-31T23:59:59Z",
                configuration: .init(),
                dataCollection: .init(),
                uiOptions: .init(layout: .init(type: .unknown("custom_layout")))
            )
        )
        let customInfo = AnalyticsSession.buildSessionLevelInfo(session: session, extraInfo: nil)
        #expect(customInfo[.layout] as? String == "custom_layout")

        session.apply(
            CheckoutSessionResponse(
                sellerId: "seller_1",
                mode: .payment,
                status: .requested,
                expiresAt: "2026-12-31T23:59:59Z",
                configuration: .init(),
                dataCollection: .init(),
                uiOptions: .init(layout: .init(type: .unknown("")))
            )
        )
        let emptyLayoutInfo = AnalyticsSession.buildSessionLevelInfo(session: session, extraInfo: nil)
        #expect(emptyLayoutInfo[.layout] == nil)
    }

    @Test func buildSessionLevelInfoWithMalformedCheckoutTokenOmitsCheckoutSessionIdAndExpressCheckout() {
        let session = Session(checkoutToken: "checkout-token")
        let info = AnalyticsSession.buildSessionLevelInfo(session: session, extraInfo: nil)
        expectFields(info, equals: [:])
        #expect(info[.checkoutSessionId] == nil)
        #expect(info[.expressCheckout] == nil)
        #expect(info[.transactionMode] == nil)
    }

    @Test func buildSessionLevelInfoOmitsEmptyPaymentIntentId() {
        let session = Session(
            paymentIntent: PaymentIntent(
                id: "",
                status: .requiresPaymentMethod,
                amount: 100,
                currency: "AUD",
                clientSecret: "client_secret"
            ),
            countryCode: "AU"
        )
        let info = AnalyticsSession.buildSessionLevelInfo(session: session, extraInfo: nil)
        #expect(info[.paymentIntentId] == nil)
    }

    @Test func bindSessionWithCheckoutSessionAppliesFieldsToSubsequentEvents() {
        let token = makeJWT(payload: ["resource_id": "seller_1:bco_events"])
        let session = Session(checkoutToken: token)
        analytics.bindSession(session: session, extraInfo: [.launchType: "hpp"])
        analytics.log(action: .paymentLaunched)

        expectInfo(
            tracker.infoEvents[0].info,
            equals: [
                "eventType": "action",
                "checkoutSessionId": "bco_events",
                "launchType": "hpp"
            ]
        )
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

    private func makeOneOffSession() -> Session {
        Session(
            paymentIntent: PaymentIntent(
                id: "int_test",
                status: .requiresPaymentMethod,
                amount: 100,
                currency: "AUD",
                clientSecret: "client_secret"
            ),
            countryCode: "AU"
        )
    }

    private func makeRecurringSession(amount: Decimal = 0) -> Session {
        Session(
            paymentIntent: PaymentIntent(
                id: "int_recurring",
                status: .requiresPaymentMethod,
                amount: amount,
                currency: "AUD",
                customerId: "cus_test",
                clientSecret: "client_secret"
            ),
            countryCode: "AU",
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .customer)
        )
    }

    private func expectInfo(
        _ actual: [String: Any],
        equals expected: [String: Any],
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        #expect(actual as NSDictionary == expected as NSDictionary, sourceLocation: sourceLocation)
    }

    private func expectFields(
        _ actual: [AnalyticEvent.Fields: Any],
        equals expected: [AnalyticEvent.Fields: Any],
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let actualRaw = actual.reduce(into: [String: Any]()) { $0[$1.key.rawValue] = $1.value }
        let expectedRaw = expected.reduce(into: [String: Any]()) { $0[$1.key.rawValue] = $1.value }
        expectInfo(actualRaw, equals: expectedRaw, sourceLocation: sourceLocation)
    }
}

private final class FakeTracker: AnalyticsTracking {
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
