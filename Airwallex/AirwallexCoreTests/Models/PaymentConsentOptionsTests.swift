//
//  PaymentConsentOptionsTests.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 18/8/25.
//  Copyright © 2025 Airwallex. All rights reserved.
//

@testable import AirwallexCore
import XCTest

final class PaymentConsentOptionsTests: XCTestCase {

    private func encodeToSnakeCaseJSON(_ value: some Encodable) throws -> [String: Any] {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        let data = try encoder.encode(value)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    func testEncoding_customer() throws {
        let model = PaymentConsentOptions(nextTriggeredBy: .customer)
        let jsonObject = try encodeToSnakeCaseJSON(model)
        XCTAssertEqual(jsonObject["next_triggered_by"] as? String, "customer")
        XCTAssertEqual(jsonObject.count, 1)
    }

    func testEncoding_merchant() throws {
        let model = PaymentConsentOptions(nextTriggeredBy: .merchant)
        let jsonObject = try encodeToSnakeCaseJSON(model)
        XCTAssertEqual(jsonObject["next_triggered_by"] as? String, "merchant")
        XCTAssertEqual(jsonObject.count, 1)
    }

    func testEncoding_merchantUnscheduled() throws {
        let model = PaymentConsentOptions(nextTriggeredBy: .merchant, merchantTriggerReason: .unscheduled)
        let jsonObject = try encodeToSnakeCaseJSON(model)
        XCTAssertEqual(jsonObject["next_triggered_by"] as? String, "merchant")
        XCTAssertEqual(jsonObject["merchant_trigger_reason"] as? String, "unscheduled")
        XCTAssertEqual(jsonObject.count, 2)
    }

    func testEncoding_merchantScheduled() throws {
        let model = PaymentConsentOptions(nextTriggeredBy: .merchant, merchantTriggerReason: .scheduled)
        let jsonObject = try encodeToSnakeCaseJSON(model)
        XCTAssertEqual(jsonObject["next_triggered_by"] as? String, "merchant")
        XCTAssertEqual(jsonObject["merchant_trigger_reason"] as? String, "scheduled")
        XCTAssertEqual(jsonObject.count, 2)
    }

    func testEncoding_merchantNilReason() throws {
        let model = PaymentConsentOptions(nextTriggeredBy: .merchant, merchantTriggerReason: nil)
        let jsonObject = try encodeToSnakeCaseJSON(model)
        XCTAssertEqual(jsonObject["next_triggered_by"] as? String, "merchant")
        XCTAssertNil(jsonObject["merchant_trigger_reason"])
        XCTAssertEqual(jsonObject.count, 1)
    }

    func testEncoding_merchantUnknownReason() throws {
        let model = PaymentConsentOptions(nextTriggeredBy: .merchant, merchantTriggerReason: MerchantTriggerReason(rawValue: "custom_reason"))
        let jsonObject = try encodeToSnakeCaseJSON(model)
        XCTAssertEqual(jsonObject["next_triggered_by"] as? String, "merchant")
        XCTAssertEqual(jsonObject["merchant_trigger_reason"] as? String, "custom_reason")
        XCTAssertEqual(jsonObject.count, 2)
    }

    func testEncoding_merchantInstallments() throws {
        let model = PaymentConsentOptions(nextTriggeredBy: .merchant, merchantTriggerReason: .installments)
        let jsonObject = try encodeToSnakeCaseJSON(model)
        XCTAssertEqual(jsonObject["next_triggered_by"] as? String, "merchant")
        XCTAssertEqual(jsonObject["merchant_trigger_reason"] as? String, "installments")
        XCTAssertEqual(jsonObject.count, 2)
    }

    func testEncoding_withTermsOfUse() throws {
        let paymentSchedule = PaymentSchedule(period: 3, periodUnit: .month)
        let termsOfUse = TermsOfUse(
            billingCycleChargeDay: 15,
            fixedPaymentAmount: Decimal(100),
            paymentAmountType: .fixed,
            paymentCurrency: "USD",
            paymentSchedule: paymentSchedule,
            totalBillingCycles: 12
        )

        let model = PaymentConsentOptions(
            nextTriggeredBy: .merchant,
            merchantTriggerReason: .scheduled,
            termsOfUse: termsOfUse
        )

        let jsonObject = try encodeToSnakeCaseJSON(model)

        XCTAssertEqual(jsonObject["next_triggered_by"] as? String, "merchant")
        XCTAssertEqual(jsonObject["merchant_trigger_reason"] as? String, "scheduled")
        XCTAssertNotNil(jsonObject["terms_of_use"])

        let termsOfUseJSON = jsonObject["terms_of_use"] as! [String: Any]
        XCTAssertEqual(termsOfUseJSON["billing_cycle_charge_day"] as? Int, 15)
        XCTAssertEqual(termsOfUseJSON["fixed_payment_amount"] as? Double, 100.00)
        XCTAssertEqual(termsOfUseJSON["payment_amount_type"] as? String, "FIXED")
        XCTAssertEqual(termsOfUseJSON["payment_currency"] as? String, "USD")
        XCTAssertEqual(termsOfUseJSON["total_billing_cycles"] as? Int, 12)

        let paymentScheduleJSON = termsOfUseJSON["payment_schedule"] as! [String: Any]
        XCTAssertEqual(paymentScheduleJSON["period"] as? Int, 3)
        XCTAssertEqual(paymentScheduleJSON["period_unit"] as? String, "MONTH")

        XCTAssertEqual(jsonObject.count, 3) // next_triggered_by, merchant_trigger_reason, terms_of_use
    }

    func testEncoding_withoutTermsOfUse() throws {
        let model = PaymentConsentOptions(
            nextTriggeredBy: .merchant,
            merchantTriggerReason: .scheduled,
            termsOfUse: nil
        )

        let jsonObject = try encodeToSnakeCaseJSON(model)

        XCTAssertEqual(jsonObject["next_triggered_by"] as? String, "merchant")
        XCTAssertEqual(jsonObject["merchant_trigger_reason"] as? String, "scheduled")
        XCTAssertNil(jsonObject["terms_of_use"])
        XCTAssertEqual(jsonObject.count, 2) // next_triggered_by, merchant_trigger_reason
    }

    func testValidate() {
        let arr: [MerchantTriggerReason] = [.scheduled, .installments, .unscheduled]
        for reason in arr {
            let model = PaymentConsentOptions(nextTriggeredBy: .customer, merchantTriggerReason: reason)
            XCTAssertNoThrow(try model.validate())
            XCTAssertNil(model.merchantTriggerReason)
        }
        for reason in arr {
            let model = PaymentConsentOptions(nextTriggeredBy: .merchant, merchantTriggerReason: reason)
            XCTAssertNoThrow(try model.validate())
            XCTAssertEqual(model.merchantTriggerReason, reason)
        }
    }

    // MARK: - Initializer Logic Tests

    func testInit_customerType_automaticallyForcesNilMerchantTriggerReason() {
        let reasons: [MerchantTriggerReason?] = [.scheduled, .unscheduled, .installments, MerchantTriggerReason(rawValue: "custom"), nil]

        for reason in reasons {
            let model = PaymentConsentOptions(
                nextTriggeredBy: .customer,
                merchantTriggerReason: reason
            )

            XCTAssertEqual(model.nextTriggeredBy, .customer)
            XCTAssertNil(
                model.merchantTriggerReason,
                "merchantTriggerReason should be forced to nil when nextTriggeredBy is .customer, regardless of input value"
            )
        }
    }

    func testInit_merchantType_preservesMerchantTriggerReason() {
        let testCases: [MerchantTriggerReason?] = [.scheduled, .unscheduled, .installments, MerchantTriggerReason(rawValue: "custom"), nil]

        for reason in testCases {
            let model = PaymentConsentOptions(
                nextTriggeredBy: .merchant,
                merchantTriggerReason: reason
            )

            XCTAssertEqual(model.nextTriggeredBy, .merchant)
            XCTAssertEqual(
                model.merchantTriggerReason,
                reason,
                "merchantTriggerReason should be preserved when nextTriggeredBy is .merchant"
            )
        }
    }
}
