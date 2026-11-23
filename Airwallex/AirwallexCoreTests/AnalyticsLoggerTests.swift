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

    init() {
        _ = isolation
        let tracker = FakeTracker()
        let logger = AnalyticsLogger.shared
        logger.updateTracker(mode: .production, tracker: tracker)
        logger.recordsWhileTesting = true
        self.tracker = tracker
        self.logger = logger
        PaymentContext.isAnalyticsEnabled = true
    }

    @Test func recordSkipsEventsWhenAnalyticsIsDisabled() {
        defer { PaymentContext.isAnalyticsEnabled = true }
        PaymentContext.isAnalyticsEnabled = false
        AnalyticsLogger.log(pageView: .paymentMethodList)
        #expect(tracker.infoEvents.isEmpty)
        #expect(tracker.errorEvents.isEmpty)
    }

    @Test func recordSkipsEventsWhileRunningTests() {
        logger.recordsWhileTesting = false
        AnalyticsLogger.log(pageView: .paymentMethodList)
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

    @Test func updateTrackerKeepsTheTrackerWhenTheModeIsUnchanged() {
        logger.bindSessionFields([.paymentIntentId: "intent_old"])
        AnalyticsLogger.log(action: .paymentLaunched)
        AnalyticsLogger.shared.updateTracker(mode: .production)
        AnalyticsLogger.log(action: .paymentSuccess)
        #expect(tracker.infoEvents.map(\.name) == ["payment_launched", "payment_success"])
        #expect(tracker.infoEvents[0].info["paymentIntentId"] as? String == "intent_old")
        #expect(tracker.infoEvents[1].info["paymentIntentId"] == nil)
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

    @Test func logPageView() {
        AnalyticsLogger.log(pageView: .wechatRedirect)
        expectInfo(tracker.infoEvents[0].info, equals: ["eventType": "page_view"])
        #expect(tracker.infoEvents[0].name == "wechat_redirect")

        AnalyticsLogger.log(pageView: .paymentRedirect, extraInfo: [.url: "https://example.com"])
        #expect(tracker.infoEvents[1].name == "payment_redirect")
        expectInfo(
            tracker.infoEvents[1].info,
            equals: ["url": "https://example.com", "eventType": "page_view"]
        )
    }

    @Test func logPaymentView() {
        AnalyticsLogger.log(paymentMethodView: .card)
        #expect(tracker.infoEvents[0].name == PaymentMethodKeys.card)
        expectInfo(tracker.infoEvents[0].info, equals: ["eventType": "payment_method_view"])

        AnalyticsLogger.log(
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
        AnalyticsLogger.log(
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

        AnalyticsLogger.log(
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
        AnalyticsLogger.log(error: errorWithTrace)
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
        AnalyticsLogger.log(error: errorFallbackStatusCode)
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
        AnalyticsLogger.log(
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
        AnalyticsLogger.log(action: .selectPayment)
        #expect(tracker.infoEvents[0].name == "select_payment")
        expectInfo(tracker.infoEvents[0].info, equals: ["eventType": "action"])

        AnalyticsLogger.log(action: .selectPayment, extraInfo: [.paymentMethod: PaymentMethodKeys.card])
        expectInfo(
            tracker.infoEvents[1].info,
            equals: ["eventType": "action", "paymentMethod": PaymentMethodKeys.card]
        )
    }

    @Test func bindSessionFields() {
        logger.bindSessionFields([
            .paymentIntentId: "test_intent_id",
            .launchType: "dropin",
            .layout: "tab",
            .transactionMode: "oneoff"
        ])
        AnalyticsLogger.log(action: .paymentLaunched)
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
        logger.bindSessionFields([.launchType: "component"])
        AnalyticsLogger.log(action: .paymentLaunched)
        expectInfo(
            tracker.infoEvents[0].info,
            equals: ["eventType": "action", "launchType": "component"]
        )
    }

    @Test func logPageViewWithBoundSession() {
        logger.bindSessionFields([.paymentIntentId: "intent_123", .expressCheckout: true])
        AnalyticsLogger.log(pageView: .paymentMethodList)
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
        logger.bindSessionFields([.paymentIntentId: "intent_456", .layout: "accordion"])
        AnalyticsLogger.log(paymentMethodView: .card)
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
        logger.bindSessionFields([.paymentIntentId: "intent_789", .transactionMode: "recurring"])
        let error = AirwallexError(code: .invalidCard, message: "Test error")
        AnalyticsLogger.log(error: error)

        let info = tracker.errorEvents[0].info
        #expect(tracker.errorEvents[0].name == "invalid_card")
        #expect(info["paymentIntentId"] as? String == "intent_789")
        #expect(info["transactionMode"] as? String == "recurring")
        #expect(info["code"] == nil)
        #expect(info["message"] as? String == "Test error")
    }

    @Test func logWithoutBoundSession() {
        AnalyticsLogger.log(action: .paymentLaunched)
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
        logger.bindSessionFields([
            .paymentIntentId: "intent_123",
            .launchType: "dropin",
            .layout: "tab"
        ])
        AnalyticsLogger.log(action: .paymentLaunched)
        expectInfo(
            tracker.infoEvents[0].info,
            equals: [
                "eventType": "action",
                "paymentIntentId": "intent_123",
                "launchType": "dropin",
                "layout": "tab"
            ]
        )

        logger.bindSessionFields([.launchType: "component", .paymentIntentId: "intent_created"])
        AnalyticsLogger.log(action: .paymentSuccess)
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

    // MARK: - buildSessionLevelInfo & bindSession

    @Test func buildSessionLevelInfoWithDefaults() {
        let session = makeOneOffSession()
        let info = AnalyticsLogger.buildSessionLevelInfo(session: session, extraInfo: nil)

        expectInfo(
            info,
            equals: [
                "expressCheckout": false,
                "transactionMode": "oneoff",
                "paymentIntentId": "int_test"
            ]
        )
    }

    @Test func buildSessionLevelInfoWithRecurringSession() {
        let session = makeRecurringSession()
        let info = AnalyticsLogger.buildSessionLevelInfo(session: session, extraInfo: nil)

        #expect(info["expressCheckout"] as? Bool == false)
        #expect(info["transactionMode"] as? String == "recurring")
        #expect(info["legacyConsentFlow"] == nil)
    }

    @Test func buildSessionLevelInfoWithRecurringWithAmount() {
        let session = makeRecurringSession(amount: 100)
        let info = AnalyticsLogger.buildSessionLevelInfo(session: session, extraInfo: nil)

        #expect(info["transactionMode"] as? String == "recurring")
        #expect(info["legacyConsentFlow"] == nil)
    }

    @Test func buildSessionLevelInfoWithExtraInfo() {
        let session = makeOneOffSession()
        let extraInfo: [AnalyticEvent.Fields: Any] = [
            .launchType: "dropin",
            .paymentMethod: PaymentMethodKeys.card
        ]

        let info = AnalyticsLogger.buildSessionLevelInfo(session: session, extraInfo: extraInfo)

        expectInfo(
            info,
            equals: [
                "expressCheckout": false,
                "transactionMode": "oneoff",
                "launchType": "dropin",
                "paymentMethod": PaymentMethodKeys.card,
                "paymentIntentId": "int_test"
            ]
        )
    }

    @Test func buildSessionLevelInfoExtraInfoOverridesDefaults() {
        let session = makeOneOffSession()
        let extraInfo: [AnalyticEvent.Fields: Any] = [
            .layout: "tab",
            .expressCheckout: true
        ]

        let info = AnalyticsLogger.buildSessionLevelInfo(session: session, extraInfo: extraInfo)

        expectInfo(
            info,
            equals: [
                "layout": "tab",
                "expressCheckout": true,
                "transactionMode": "oneoff",
                "paymentIntentId": "int_test"
            ]
        )
    }

    @Test func bindSessionAppliesSessionFieldsToSubsequentEvents() {
        let session = makeOneOffSession()
        logger.bindSession(session: session, extraInfo: [.launchType: "dropin"])
        AnalyticsLogger.log(action: .paymentLaunched)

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
