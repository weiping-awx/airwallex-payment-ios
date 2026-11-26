//
//  AWXPaymentConsentExtensionsTests.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 25/8/25.
//  Copyright © 2025 Airwallex. All rights reserved.
//

@testable import AirwallexPayment
import XCTest

class AWXPaymentConsentExtensionsTests: XCTestCase {

    func testIsCITConsentWhenNextTriggeredByCustomer() {
        let paymentConsent = PaymentConsent(id: "cst_1", nextTriggeredBy: .customer)
        XCTAssertTrue(paymentConsent.isCITConsent)
    }

    func testIsCITConsentWhenNextTriggeredByMerchant() {
        let paymentConsent = PaymentConsent(id: "cst_1", nextTriggeredBy: .merchant)
        XCTAssertFalse(paymentConsent.isCITConsent)
    }

    func testIsCITConsentWhenNextTriggeredByUnknown() {
        let paymentConsent = PaymentConsent(id: "cst_1", nextTriggeredBy: NextTriggerBy(rawValue: ""))
        XCTAssertFalse(paymentConsent.isCITConsent)
    }

    func testIsMITConsentWhenNextTriggeredByMerchant() {
        let paymentConsent = PaymentConsent(id: "cst_1", nextTriggeredBy: .merchant)
        XCTAssertTrue(paymentConsent.isMITConsent)
    }

    func testIsMITConsentWhenNextTriggeredByCustomer() {
        let paymentConsent = PaymentConsent(id: "cst_1", nextTriggeredBy: .customer)
        XCTAssertFalse(paymentConsent.isMITConsent)
    }

    func testIsMITConsentWhenNextTriggeredByUnknown() {
        let paymentConsent = PaymentConsent(id: "cst_1", nextTriggeredBy: NextTriggerBy(rawValue: ""))
        XCTAssertFalse(paymentConsent.isMITConsent)
    }
}
