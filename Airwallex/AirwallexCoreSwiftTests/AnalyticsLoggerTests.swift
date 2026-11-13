//
//  AnalyticsLoggerTests.swift
//  AirwallexCoreSwiftTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirTracker
import AirwallexCore
@testable import AirwallexCoreSwift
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
        logger.logPageView(withName: "bank_list")
        #expect(tracker.infoEvents.isEmpty)
        #expect(tracker.errorEvents.isEmpty)
    }

    @Test func recordSkipsEventsWhileRunningTests() {
        logger.recordsWhileTesting = false
        logger.logPageView(withName: "bank_list")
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
        logger.bindSessionLevelInfo(["paymentIntentId": "intent_old"])
        logger.logAction(withName: "kept")
        AnalyticsLogger.shared.updateTracker(mode: .production)
        logger.logAction(withName: "still-kept")
        #expect(tracker.infoEvents.map(\.name) == ["kept", "still-kept"])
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
        logger.logPageView(withName: "bank_list")
        expectInfo(tracker.infoEvents[0].info, equals: ["eventType": "page_view"])
        #expect(tracker.infoEvents[0].name == "bank_list")

        logger.logPageView(withName: "bank_list", additionalInfo: ["bank": "ABC"])
        #expect(tracker.infoEvents[1].name == "bank_list")
        expectInfo(tracker.infoEvents[1].info, equals: ["bank": "ABC", "eventType": "page_view"])
    }

    @Test func logPaymentView() {
        logger.logPaymentMethodView(withName: PaymentMethodKeys.card)
        #expect(tracker.infoEvents[0].name == PaymentMethodKeys.card)
        expectInfo(tracker.infoEvents[0].info, equals: ["eventType": "payment_method_view"])

        logger.logPaymentMethodView(withName: PaymentMethodKeys.card, additionalInfo: ["bank": "ABC"])
        expectInfo(tracker.infoEvents[1].info, equals: ["bank": "ABC", "eventType": "payment_method_view"])
    }

    @Test func logError() {
        let eventName = "confirm_payment"
        let error = NSError(domain: "airwallex", code: 100, userInfo: ["message": "something"])
        logger.logError(error, withEventName: eventName)

        #expect(tracker.errorEvents[0].name == eventName)
        #expect(tracker.errorEvents[0].info["code"] as? String == "100")
        #expect(!(tracker.errorEvents[0].info["message"] as? String ?? "").isEmpty)

        logger.logError(withName: eventName, additionalInfo: ["bank": "ABC"])
        expectInfo(tracker.errorEvents[1].info, equals: ["bank": "ABC"])
    }

    @Test func logRequestFailure() {
        let responseWithTrace = HTTPURLResponse(
            url: URL(string: "http://airwallex.com")!,
            statusCode: 400,
            httpVersion: nil,
            headerFields: ["X-B3-TraceId": "trace_789"]
        )
        logger.logRequestFailure(
            name: "confirm_payment",
            failure: HTTPErrorLog(
                requestID: "123456",
                response: responseWithTrace,
                errorResponse: APIErrorResponse(message: "abc", code: "invalid_key"),
                networkError: nil
            )
        )
        #expect(tracker.errorEvents[0].name == "confirm_payment")
        expectInfo(
            tracker.errorEvents[0].info,
            equals: [
                "message": "abc",
                "code": "invalid_key",
                "eventType": "pa_api_request",
                "url": "http://airwallex.com",
                "request_id": "123456",
                "trace_id": "trace_789"
            ]
        )

        let networkError = NSError(
            domain: NSURLErrorDomain,
            code: NSURLErrorTimedOut,
            userInfo: [NSLocalizedDescriptionKey: "timed out"]
        )
        let responseWithoutTrace = HTTPURLResponse(
            url: URL(string: "http://airwallex.com")!,
            statusCode: 500,
            httpVersion: nil,
            headerFields: nil
        )
        logger.logRequestFailure(
            name: "confirm_payment",
            failure: HTTPErrorLog(
                requestID: nil,
                response: responseWithoutTrace,
                errorResponse: APIErrorResponse(message: "", code: ""),
                networkError: networkError
            )
        )
        expectInfo(
            tracker.errorEvents[1].info,
            equals: [
                "eventType": "pa_api_request",
                "code": "500",
                "url": "http://airwallex.com",
                "message": "timed out"
            ]
        )

        logger.logRequestFailure(
            name: "get_payment_consents",
            failure: HTTPErrorLog(
                requestID: nil,
                response: nil,
                errorResponse: APIErrorResponse(message: "", code: ""),
                networkError: networkError
            )
        )
        expectInfo(
            tracker.errorEvents[2].info,
            equals: [
                "eventType": "pa_api_request",
                "code": "-1",
                "message": "timed out"
            ]
        )
    }

    @Test func logAction() {
        logger.logAction(withName: "select_payment")
        #expect(tracker.infoEvents[0].name == "select_payment")
        expectInfo(tracker.infoEvents[0].info, equals: ["eventType": "action"])

        logger.logAction(withName: "select_payment", additionalInfo: ["method": "card"])
        expectInfo(tracker.infoEvents[1].info, equals: ["eventType": "action", "method": "card"])
    }

    @Test func bindSession() {
        logger.bindSessionLevelInfo([
            "paymentIntentId": "test_intent_id",
            "launchType": "dropin",
            "layout": "tab",
            "transactionMode": "oneoff"
        ])
        logger.logAction(withName: "test_action")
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
        logger.bindSessionLevelInfo(["launchType": "component"])
        logger.logAction(withName: "test_action")
        expectInfo(
            tracker.infoEvents[0].info,
            equals: ["eventType": "action", "launchType": "component"]
        )
    }

    @Test func bindExtraCommonData() {
        tracker.extraCommonData = ["existingKey": "existingValue"]
        logger.bindExtraCommonData(["newKey": "newValue", "anotherKey": "anotherValue"])
        expectInfo(
            tracker.extraCommonData,
            equals: [
                "existingKey": "existingValue",
                "newKey": "newValue",
                "anotherKey": "anotherValue"
            ]
        )
    }

    @Test func logPageViewWithBoundSession() {
        logger.bindSessionLevelInfo(["paymentIntentId": "intent_123", "expressCheckout": true])
        logger.logPageView(withName: "payment_method_list")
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
        logger.bindSessionLevelInfo(["paymentIntentId": "intent_456", "layout": "accordion"])
        logger.logPaymentMethodView(withName: PaymentMethodKeys.card)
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
        logger.bindSessionLevelInfo(["paymentIntentId": "intent_789", "transactionMode": "recurring"])
        let error = NSError(domain: "test", code: 100, userInfo: [NSLocalizedDescriptionKey: "Test error"])
        logger.logError(error, withEventName: "payment_failed")

        let info = tracker.errorEvents[0].info
        #expect(info["paymentIntentId"] as? String == "intent_789")
        #expect(info["transactionMode"] as? String == "recurring")
        #expect(info["code"] as? String == "100")
        #expect(info["message"] as? String == "Test error")
    }

    @Test func logWithoutBoundSession() {
        logger.logAction(withName: "test_action")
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

    @Test func bindSessionLevelInfoMergesKeys() {
        logger.bindSessionLevelInfo([
            "paymentIntentId": "intent_123",
            "launchType": "dropin",
            "layout": "tab"
        ])
        logger.logAction(withName: "action1")
        expectInfo(
            tracker.infoEvents[0].info,
            equals: [
                "eventType": "action",
                "paymentIntentId": "intent_123",
                "launchType": "dropin",
                "layout": "tab"
            ]
        )

        logger.bindSessionLevelInfo(["launchType": "component", "paymentIntentId": "intent_created"])
        logger.logAction(withName: "action2")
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
