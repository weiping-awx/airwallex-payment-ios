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
        PaymentContext.isAnalyticsEnabled = true
        let tracker = FakeTracker()
        let logger = AnalyticsLogger()
        logger.recordsWhileTesting = true
        logger.makeTracker = { _ in tracker }
        self.tracker = tracker
        self.logger = logger
    }

    @Test func recordSkipsEventsWhileRunningTests() {
        logger.recordsWhileTesting = false
        logger.initializeTracker(forMode: .productionMode)
        logger.logPageView(withName: "bank_list")
        #expect(tracker.infoEvents.isEmpty)
        #expect(tracker.errorEvents.isEmpty)
    }

    @Test func sharedReturnsTheSameInstance() {
        #expect(AnalyticsLogger.shared() === AnalyticsLogger.shared())
    }

    @Test func initializeCopiesMerchantAppInfo() {
        logger.initializeTracker(forMode: .productionMode)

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

    @Test func initializeDoesNothingWhenAnalyticsIsDisabled() {
        PaymentContext.isAnalyticsEnabled = false
        defer { PaymentContext.isAnalyticsEnabled = true }

        var created = false
        logger.makeTracker = { _ in
            created = true
            return FakeTracker()
        }
        logger.initializeTracker(forMode: .demoMode)

        #expect(!created)
        #expect(logger.trackerEnvironment() == .demo)
    }

    @Test func initializeKeepsTrackerWhenModeIsUnchanged() {
        var creations = 0
        logger.makeTracker = { _ in
            creations += 1
            return FakeTracker()
        }
        logger.initializeTracker(forMode: .productionMode)
        logger.initializeTracker(forMode: .productionMode)
        #expect(creations == 1)
    }

    @Test func initializeRecreatesTrackerWhenModeChangesAndKeepsCommonData() {
        var created: [FakeTracker] = []
        logger.makeTracker = { _ in
            let tracker = FakeTracker()
            created.append(tracker)
            return tracker
        }
        logger.initializeTracker(forMode: .productionMode)
        created[0].extraCommonData["accountId"] = "acct_123"
        logger.initializeTracker(forMode: .demoMode)

        #expect(created.count == 2)
        #expect(created[1].extraCommonData["accountId"] as? String == "acct_123")
    }

    @Test func setAccountIDMergesIntoCommonData() {
        logger.initializeTracker(forMode: .productionMode)
        let accountID = "5a1d6022-2fbb-4a5e-a428-d3ae8a26a123"
        logger.setAccountID(accountID)

        #expect(tracker.extraCommonData["accountId"] as? String == accountID)
        #expect(tracker.extraCommonData["framework"] as? String == "native")
    }

    @Test func setAccountIDIgnoresAnEmptyID() {
        logger.initializeTracker(forMode: .productionMode)
        logger.setAccountID("")
        #expect(tracker.extraCommonData["accountId"] == nil)
    }

    @Test func logPageView() {
        logger.initializeTracker(forMode: .productionMode)
        logger.logPageView(withName: "bank_list")
        expectInfo(tracker.infoEvents[0].info, equals: ["eventType": "page_view"])
        #expect(tracker.infoEvents[0].name == "bank_list")

        logger.logPageView(withName: "bank_list", additionalInfo: ["bank": "ABC"])
        #expect(tracker.infoEvents[1].name == "bank_list")
        expectInfo(tracker.infoEvents[1].info, equals: ["bank": "ABC", "eventType": "page_view"])
    }

    @Test func logPaymentView() {
        logger.initializeTracker(forMode: .productionMode)
        logger.logPaymentMethodView(withName: AWXCardKey)
        #expect(tracker.infoEvents[0].name == AWXCardKey)
        expectInfo(tracker.infoEvents[0].info, equals: ["eventType": "payment_method_view"])

        logger.logPaymentMethodView(withName: AWXCardKey, additionalInfo: ["bank": "ABC"])
        expectInfo(tracker.infoEvents[1].info, equals: ["bank": "ABC", "eventType": "payment_method_view"])
    }

    @Test func logError() {
        logger.initializeTracker(forMode: .productionMode)
        let eventName = "confirm_payment"
        let error = NSError(domain: "airwallex", code: 100, userInfo: ["message": "something"])
        logger.logError(error, withEventName: eventName)

        #expect(tracker.errorEvents[0].name == eventName)
        #expect(tracker.errorEvents[0].info["code"] as? String == "100")
        #expect(!(tracker.errorEvents[0].info["message"] as? String ?? "").isEmpty)

        logger.logError(withName: eventName, additionalInfo: ["bank": "ABC"])
        expectInfo(tracker.errorEvents[1].info, equals: ["bank": "ABC"])

        let url = URL(string: "http://airwallex.com")!
        let response = AWXAPIErrorResponse(message: "abc", code: "invalid_key")
        logger.logError(
            withName: eventName,
            url: url,
            response: response,
            additionalInfo: ["requestId": "123456"]
        )
        expectInfo(
            tracker.errorEvents[2].info,
            equals: [
                "message": "abc",
                "code": "invalid_key",
                "eventType": "pa_api_request",
                "url": "http://airwallex.com",
                "requestId": "123456"
            ]
        )
    }

    @Test func logAction() {
        logger.initializeTracker(forMode: .productionMode)
        logger.logAction(withName: "select_payment")
        #expect(tracker.infoEvents[0].name == "select_payment")
        expectInfo(tracker.infoEvents[0].info, equals: ["eventType": "action"])

        logger.logAction(withName: "select_payment", additionalInfo: ["method": "card"])
        expectInfo(tracker.infoEvents[1].info, equals: ["eventType": "action", "method": "card"])
    }

    @Test func bindSession() {
        logger.initializeTracker(forMode: .productionMode)
        logger.bindSession(
            makeSession(intentID: "test_intent_id"),
            additionalInfo: [
                "launchType": "dropin",
                "layout": "tab",
                "transactionMode": "oneoff"
            ]
        )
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
        logger.initializeTracker(forMode: .productionMode)
        logger.bindSession(makeSessionWithoutPaymentIntent(), additionalInfo: ["launchType": "component"])
        logger.logAction(withName: "test_action")
        expectInfo(
            tracker.infoEvents[0].info,
            equals: ["eventType": "action", "launchType": "component"]
        )
    }

    @Test func bindExtraCommonData() {
        logger.initializeTracker(forMode: .productionMode)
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
        logger.initializeTracker(forMode: .productionMode)
        logger.bindSession(makeSession(intentID: "intent_123"), additionalInfo: ["expressCheckout": true])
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
        logger.initializeTracker(forMode: .productionMode)
        logger.bindSession(makeSession(intentID: "intent_456"), additionalInfo: ["layout": "accordion"])
        logger.logPaymentMethodView(withName: AWXCardKey)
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
        logger.initializeTracker(forMode: .productionMode)
        logger.bindSession(makeSession(intentID: "intent_789"), additionalInfo: ["transactionMode": "recurring"])
        let error = NSError(domain: "test", code: 100, userInfo: [NSLocalizedDescriptionKey: "Test error"])
        logger.logError(error, withEventName: "payment_failed")

        let info = tracker.errorEvents[0].info
        #expect(info["paymentIntentId"] as? String == "intent_789")
        #expect(info["transactionMode"] as? String == "recurring")
        #expect(info["code"] as? String == "100")
        #expect(info["message"] as? String == "Test error")
    }

    @Test func logWithoutBoundSession() {
        logger.initializeTracker(forMode: .productionMode)
        logger.logAction(withName: "test_action")
        expectInfo(tracker.infoEvents[0].info, equals: ["eventType": "action"])
    }

    @Test func trackerEnvironment() {
        logger.initializeTracker(forMode: .demoMode)
        #expect(logger.trackerEnvironment() == .demo)
        logger.initializeTracker(forMode: .stagingMode)
        #expect(logger.trackerEnvironment() == .staging)
        logger.initializeTracker(forMode: .productionMode)
        #expect(logger.trackerEnvironment() == .prod)
        logger.initializeTracker(forMode: .previewMode)
        #expect(logger.trackerEnvironment() == .preview)
    }

    @Test func bindSessionResetsAdditionalInfo() {
        logger.initializeTracker(forMode: .productionMode)
        let session = makeSession(intentID: "intent_123")
        logger.bindSession(session, additionalInfo: ["launchType": "dropin", "layout": "tab"])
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

        logger.bindSession(session, additionalInfo: ["launchType": "component"])
        logger.logAction(withName: "action2")
        expectInfo(
            tracker.infoEvents[1].info,
            equals: [
                "eventType": "action",
                "paymentIntentId": "intent_123",
                "launchType": "component"
            ]
        )
    }

    private func makeSession(intentID: String) -> Session {
        let intent = AWXPaymentIntent()
        intent.id = intentID
        return Session(paymentIntent: intent, countryCode: "AU")
    }

    private func makeSessionWithoutPaymentIntent() -> Session {
        let provider = MockPaymentIntentProvider(
            customerId: nil,
            currency: "AUD",
            amount: NSDecimalNumber(value: 1)
        )
        return Session(paymentIntentProvider: provider, countryCode: "AU")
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
