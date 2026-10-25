//
//  EventsTests.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 2025/4/11.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
import UIKit
import XCTest

class EventsTests: XCTestCase {
   
    func testProcessEventInfo() {
        let event = AnalyticEvent.PaymentMethodView.applePay
        let field = AnalyticEvent.Fields.subtype
        let additionalInfo = [field: field.rawValue]
        let (processedName, processedInfo) = AnalyticsLogger.processEventInfo(event: event, extraInfo: additionalInfo)
        XCTAssertEqual(processedName, event.rawValue)
        XCTAssertEqual(processedInfo.count, 1)
        let value = processedInfo[field.rawValue] as? String
        XCTAssertNotNil(value)
        XCTAssertEqual(value, field.rawValue)
    }
    
    enum MockError: ErrorLoggable {
        case foo
        
        var eventName: String {
            return "mock_error_name"
        }
        
        var eventType: String? {
            return "mock_error_type"
        }
        
        var errorDescription: String? {
            return "mock_error_description"
        }
    }
    
    func testProcessErrorInfo() {
        let error = MockError.foo
        let (processedName, processedInfo) = AnalyticsLogger.processErrorInfo(
            error: error,
            extraInfo: [AnalyticEvent.Fields.value: "mock_value"]
        )
        XCTAssertEqual(processedName, error.eventName)
        guard let info = processedInfo as? [String: String] else {
            XCTFail()
            return
        }

        let expected = [
            "value": "mock_value",
            AnalyticEvent.Fields.message.rawValue: error.localizedDescription,
            AnalyticEvent.Fields.eventType.rawValue: error.eventType,
        ]
        XCTAssertEqual(info, expected)
    }

    // MARK: - buildSessionLevelInfo Tests

    func testBuildSessionLevelInfoWithDefaults() {
        let session = TestSessionFactory.session()

        let info = AnalyticsLogger.buildSessionLevelInfo(session: session, extraInfo: nil)

        XCTAssertEqual(info["expressCheckout"] as? Bool, false)
        XCTAssertEqual(info["transactionMode"] as? String, "oneoff")
        XCTAssertEqual(info["paymentIntentId"] as? String, "int_test")
        XCTAssertEqual(info.count, 3)
    }

    func testBuildSessionLevelInfoWithRecurringSession() {
        let session = TestSessionFactory.recurringSession()

        let info = AnalyticsLogger.buildSessionLevelInfo(session: session, extraInfo: nil)

        XCTAssertEqual(info["expressCheckout"] as? Bool, false)
        XCTAssertEqual(info["transactionMode"] as? String, "recurring")
        XCTAssertNil(info["legacyConsentFlow"])
    }

    func testBuildSessionLevelInfoWithRecurringWithIntentSession() {
        let session = TestSessionFactory.recurringSession(amount: 100)

        let info = AnalyticsLogger.buildSessionLevelInfo(session: session, extraInfo: nil)

        XCTAssertEqual(info["transactionMode"] as? String, "recurring")
        XCTAssertNil(info["legacyConsentFlow"])
    }

    func testBuildSessionLevelInfoWithRecurringSessionZeroAmount() {
        let session = TestSessionFactory.recurringSession()

        let info = AnalyticsLogger.buildSessionLevelInfo(session: session, extraInfo: nil)

        XCTAssertEqual(info["transactionMode"] as? String, "recurring")
        XCTAssertNil(info["legacyConsentFlow"])
    }

    func testBuildSessionLevelInfoWithExtraInfo() {
        let session = TestSessionFactory.session()

        let extraInfo: [AnalyticEvent.Fields: Any] = [
            .launchType: "dropin",
            .paymentMethod: PaymentMethodKeys.card
        ]

        let info = AnalyticsLogger.buildSessionLevelInfo(session: session, extraInfo: extraInfo)

        XCTAssertEqual(info["expressCheckout"] as? Bool, false)
        XCTAssertEqual(info["transactionMode"] as? String, "oneoff")
        XCTAssertEqual(info["launchType"] as? String, "dropin")
        XCTAssertEqual(info["paymentMethod"] as? String, PaymentMethodKeys.card)
        XCTAssertEqual(info["paymentIntentId"] as? String, "int_test")
        XCTAssertEqual(info.count, 5)
    }

    func testBuildSessionLevelInfoExtraInfoOverridesDefaults() {
        let session = TestSessionFactory.session()

        let extraInfo: [AnalyticEvent.Fields: Any] = [
            .layout: "tab",
            .expressCheckout: true
        ]

        let info = AnalyticsLogger.buildSessionLevelInfo(session: session, extraInfo: extraInfo)

        // extraInfo should override default values
        XCTAssertEqual(info["layout"] as? String, "tab")
        XCTAssertEqual(info["expressCheckout"] as? Bool, true)
        XCTAssertEqual(info["transactionMode"] as? String, "oneoff")
        XCTAssertEqual(info["paymentIntentId"] as? String, "int_test")
        XCTAssertEqual(info.count, 4)
    }
}
