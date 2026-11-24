//
//  TermsOfUseTests.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 2025/9/9.
//  Copyright © 2025 Airwallex. All rights reserved.
//

@testable import AirwallexCore
import Foundation
import XCTest

final class TermsOfUseTests: XCTestCase {

    private var sampleStartDate: Date!
    private var sampleEndDate: Date!
    private var paymentSchedule: PaymentSchedule!

    override func setUpWithError() throws {
        try super.setUpWithError()

        let calendar = Calendar.current
        sampleStartDate = calendar.date(from: DateComponents(year: 2025, month: 9, day: 1))
        sampleEndDate = calendar.date(from: DateComponents(year: 2026, month: 9, day: 1))

        paymentSchedule = PaymentSchedule(period: 1, periodUnit: .month)
    }

    private func encodeToSnakeCaseJSON(_ value: some Encodable) throws -> [String: Any] {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        let data = try encoder.encode(value)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    // MARK: - Initialization Tests

    func testInit_withDefaultParameters() {
        let termsOfUse = TermsOfUse(paymentAmountType: .fixed)

        XCTAssertEqual(termsOfUse.billingCycleChargeDay, 0)
        XCTAssertNil(termsOfUse.endDate)
        XCTAssertNil(termsOfUse.firstPaymentAmount)
        XCTAssertNil(termsOfUse.fixedPaymentAmount)
        XCTAssertNil(termsOfUse.maxPaymentAmount)
        XCTAssertNil(termsOfUse.minPaymentAmount)
        XCTAssertEqual(termsOfUse.paymentAmountType, .fixed)
        XCTAssertNil(termsOfUse.paymentCurrency)
        XCTAssertNil(termsOfUse.paymentSchedule)
        XCTAssertNil(termsOfUse.startDate)
        XCTAssertEqual(termsOfUse.totalBillingCycles, 0)
    }

    func testInit_withAllParameters() {
        let firstPaymentAmount = Decimal(string: "100.50")!
        let fixedPaymentAmount = Decimal(string: "50.00")!
        let maxPaymentAmount = Decimal(string: "200.00")!
        let minPaymentAmount = Decimal(string: "10.00")!

        let termsOfUse = TermsOfUse(
            billingCycleChargeDay: 15,
            endDate: sampleEndDate,
            firstPaymentAmount: firstPaymentAmount,
            fixedPaymentAmount: fixedPaymentAmount,
            maxPaymentAmount: maxPaymentAmount,
            minPaymentAmount: minPaymentAmount,
            paymentAmountType: .variable,
            paymentCurrency: "USD",
            paymentSchedule: paymentSchedule,
            startDate: sampleStartDate,
            totalBillingCycles: 12
        )

        XCTAssertEqual(termsOfUse.billingCycleChargeDay, 15)
        XCTAssertEqual(termsOfUse.endDate, sampleEndDate)
        XCTAssertEqual(termsOfUse.firstPaymentAmount, firstPaymentAmount)
        XCTAssertEqual(termsOfUse.fixedPaymentAmount, fixedPaymentAmount)
        XCTAssertEqual(termsOfUse.maxPaymentAmount, maxPaymentAmount)
        XCTAssertEqual(termsOfUse.minPaymentAmount, minPaymentAmount)
        XCTAssertEqual(termsOfUse.paymentAmountType, .variable)
        XCTAssertEqual(termsOfUse.paymentCurrency, "USD")
        XCTAssertEqual(termsOfUse.paymentSchedule, paymentSchedule)
        XCTAssertEqual(termsOfUse.startDate, sampleStartDate)
        XCTAssertEqual(termsOfUse.totalBillingCycles, 12)
    }

    // MARK: - PaymentAmountType Enum Tests

    func testPaymentAmountType_allCases() {
        XCTAssertEqual(PaymentAmountType.allCases.count, 2)
        XCTAssertTrue(PaymentAmountType.allCases.contains(.fixed))
        XCTAssertTrue(PaymentAmountType.allCases.contains(.variable))
        XCTAssertEqual(PaymentAmountType.fixed.rawValue, "FIXED")
        XCTAssertEqual(PaymentAmountType.variable.rawValue, "VARIABLE")
    }

    // MARK: - PeriodUnit Enum Tests

    func testPeriodUnit_allCases() {
        XCTAssertEqual(PeriodUnit.allCases.count, 4)
        XCTAssertTrue(PeriodUnit.allCases.contains(.day))
        XCTAssertTrue(PeriodUnit.allCases.contains(.week))
        XCTAssertTrue(PeriodUnit.allCases.contains(.month))
        XCTAssertTrue(PeriodUnit.allCases.contains(.year))
        XCTAssertEqual(PeriodUnit.day.rawValue, "DAY")
        XCTAssertEqual(PeriodUnit.week.rawValue, "WEEK")
        XCTAssertEqual(PeriodUnit.month.rawValue, "MONTH")
        XCTAssertEqual(PeriodUnit.year.rawValue, "YEAR")
    }

    // MARK: - PaymentSchedule Tests

    func testPaymentSchedule_init() {
        let schedule = PaymentSchedule(period: 2, periodUnit: .week)

        XCTAssertEqual(schedule.period, 2)
        XCTAssertEqual(schedule.periodUnit, .week)
    }

    func testPaymentSchedule_initWithDefaultPeriod() {
        let schedule = PaymentSchedule(periodUnit: .month)

        XCTAssertEqual(schedule.period, 1)
        XCTAssertEqual(schedule.periodUnit, .month)
    }

    // MARK: - Encoding Tests

    func testTermsOfUse_encodeToJSON_basic() throws {
        let termsOfUse = TermsOfUse(paymentAmountType: .fixed)
        let json = try encodeToSnakeCaseJSON(termsOfUse)

        XCTAssertEqual(json["payment_amount_type"] as? String, "FIXED")
        XCTAssertTrue(json.keys.count >= 1, "JSON should contain at least the payment_amount_type")
    }

    func testTermsOfUse_encodeToJSON_fixedAmountType() throws {
        let fixedAmount = Decimal(string: "99.99")!
        let termsOfUse = TermsOfUse(
            fixedPaymentAmount: fixedAmount,
            paymentAmountType: .fixed
        )

        let json = try encodeToSnakeCaseJSON(termsOfUse)

        XCTAssertEqual(json["payment_amount_type"] as? String, "FIXED")
        XCTAssertEqual(json["fixed_payment_amount"] as? Double, 99.99)
    }

    func testTermsOfUse_encodeToJSON_variableAmountType() throws {
        let minAmount = Decimal(string: "10.00")!
        let maxAmount = Decimal(string: "500.00")!
        let termsOfUse = TermsOfUse(
            maxPaymentAmount: maxAmount,
            minPaymentAmount: minAmount,
            paymentAmountType: .variable
        )

        let json = try encodeToSnakeCaseJSON(termsOfUse)

        XCTAssertEqual(json["payment_amount_type"] as? String, "VARIABLE")
        XCTAssertEqual(json["min_payment_amount"] as? Double, 10.00)
        XCTAssertEqual(json["max_payment_amount"] as? Double, 500.00)
    }

    func testTermsOfUse_encodeToJSON_withPaymentSchedule() throws {
        let schedule = PaymentSchedule(period: 3, periodUnit: .month)
        let termsOfUse = TermsOfUse(
            paymentAmountType: .fixed,
            paymentSchedule: schedule
        )

        let json = try encodeToSnakeCaseJSON(termsOfUse)

        XCTAssertNotNil(json["payment_schedule"])
        let scheduleJSON = json["payment_schedule"] as! [String: Any]
        XCTAssertEqual(scheduleJSON["period"] as? Int, 3)
        XCTAssertEqual(scheduleJSON["period_unit"] as? String, "MONTH")
    }

    func testTermsOfUse_encodeToJSON_billingCycleAndTotalCycles() throws {
        let termsOfUse = TermsOfUse(
            billingCycleChargeDay: 5,
            paymentAmountType: .fixed,
            totalBillingCycles: 24
        )

        let json = try encodeToSnakeCaseJSON(termsOfUse)

        XCTAssertEqual(json["billing_cycle_charge_day"] as? Int, 5)
        XCTAssertEqual(json["total_billing_cycles"] as? Int, 24)
    }

    func testTermsOfUse_encodeToJSON_zeroBillingCycleAndTotalCycles() throws {
        let termsOfUse = TermsOfUse(
            billingCycleChargeDay: 0,
            paymentAmountType: .fixed,
            totalBillingCycles: 0
        )

        let json = try encodeToSnakeCaseJSON(termsOfUse)

        XCTAssertNil(json["billing_cycle_charge_day"])
        XCTAssertNil(json["total_billing_cycles"])
    }

    func testTermsOfUse_encodeToJSON_currencyAndDates() throws {
        let calendar = Calendar.current
        let startDate = calendar.date(from: DateComponents(year: 2025, month: 1, day: 15))!
        let endDate = calendar.date(from: DateComponents(year: 2025, month: 12, day: 15))!

        let termsOfUse = TermsOfUse(
            endDate: endDate,
            paymentAmountType: .variable,
            paymentCurrency: "GBP",
            startDate: startDate
        )

        let json = try encodeToSnakeCaseJSON(termsOfUse)

        XCTAssertEqual(json["payment_currency"] as? String, "GBP")
        XCTAssertEqual(json["start_date"] as? String, "2025-01-15")
        XCTAssertEqual(json["end_date"] as? String, "2025-12-15")
    }

    func testTermsOfUse_encodeToJSON_allDecimalFields() throws {
        let firstPayment = Decimal(string: "150.75")!
        let fixedPayment = Decimal(string: "100.00")!
        let maxPayment = Decimal(string: "999.99")!
        let minPayment = Decimal(string: "1.00")!

        let termsOfUse = TermsOfUse(
            firstPaymentAmount: firstPayment,
            fixedPaymentAmount: fixedPayment,
            maxPaymentAmount: maxPayment,
            minPaymentAmount: minPayment,
            paymentAmountType: .fixed
        )

        let json = try encodeToSnakeCaseJSON(termsOfUse)

        XCTAssertEqual(json["first_payment_amount"] as? Double, 150.75)
        XCTAssertEqual(json["fixed_payment_amount"] as? Double, 100.00)
        XCTAssertEqual(json["max_payment_amount"] as? Double, 999.99)
        XCTAssertEqual(json["min_payment_amount"] as? Double, 1.00)
    }

    func testTermsOfUse_encodeToJSON_edgeCaseDecimalValues() throws {
        let verySmallAmount = Decimal(string: "0.01")!
        let veryLargeAmount = Decimal(string: "99999999.99")!
        let zeroAmount = Decimal.zero

        let termsOfUse = TermsOfUse(
            firstPaymentAmount: verySmallAmount,
            fixedPaymentAmount: veryLargeAmount,
            minPaymentAmount: zeroAmount,
            paymentAmountType: .fixed
        )

        let json = try encodeToSnakeCaseJSON(termsOfUse)

        XCTAssertEqual(json["first_payment_amount"] as? Double, 0.01)
        XCTAssertEqual(json["fixed_payment_amount"] as? Double, 99999999.99)
        XCTAssertEqual(json["min_payment_amount"] as? Double, 0.0)
    }

    func testTermsOfUse_encodeToJSON_withNilValues() throws {
        let termsOfUse = TermsOfUse(paymentAmountType: .variable)
        let json = try encodeToSnakeCaseJSON(termsOfUse)

        XCTAssertNil(json["billing_cycle_charge_day"])
        XCTAssertNil(json["total_billing_cycles"])
        XCTAssertNil(json["end_date"])
        XCTAssertNil(json["first_payment_amount"])
        XCTAssertNil(json["fixed_payment_amount"])
        XCTAssertNil(json["max_payment_amount"])
        XCTAssertNil(json["min_payment_amount"])
        XCTAssertNil(json["payment_currency"])
        XCTAssertNil(json["payment_schedule"])
        XCTAssertNil(json["start_date"])
        XCTAssertEqual(json["payment_amount_type"] as? String, "VARIABLE")
    }

    func testTermsOfUse_encoding() throws {
        let firstPaymentAmount = Decimal(string: "100.50")!
        let fixedPaymentAmount = Decimal(string: "50.00")!

        let termsOfUse = TermsOfUse(
            billingCycleChargeDay: 15,
            endDate: sampleEndDate,
            firstPaymentAmount: firstPaymentAmount,
            fixedPaymentAmount: fixedPaymentAmount,
            paymentAmountType: .fixed,
            paymentCurrency: "USD",
            paymentSchedule: paymentSchedule,
            startDate: sampleStartDate,
            totalBillingCycles: 12
        )

        let json = try encodeToSnakeCaseJSON(termsOfUse)

        XCTAssertEqual(json["billing_cycle_charge_day"] as? Int, 15)
        XCTAssertEqual(json["end_date"] as? String, "2026-09-01")
        XCTAssertEqual(json["first_payment_amount"] as? Double, 100.50)
        XCTAssertEqual(json["fixed_payment_amount"] as? Double, 50.00)
        XCTAssertEqual(json["payment_amount_type"] as? String, "FIXED")
        XCTAssertEqual(json["payment_currency"] as? String, "USD")
        XCTAssertEqual(json["start_date"] as? String, "2025-09-01")
        XCTAssertEqual(json["total_billing_cycles"] as? Int, 12)
        XCTAssertNotNil(json["payment_schedule"])
    }

    func testPaymentSchedule_encoding() throws {
        let schedule = PaymentSchedule(period: 2, periodUnit: .week)
        let json = try encodeToSnakeCaseJSON(schedule)

        XCTAssertEqual(json["period"] as? Int, 2)
        XCTAssertEqual(json["period_unit"] as? String, "WEEK")
    }

    func testPaymentSchedule_encodingWithZeroPeriod() throws {
        let schedule = PaymentSchedule(period: 0, periodUnit: .day)
        let json = try encodeToSnakeCaseJSON(schedule)

        XCTAssertNil(json["period"])
        XCTAssertEqual(json["period_unit"] as? String, "DAY")
    }

    // MARK: - Helper Function Tests

    func testFormatPaymentAmountType() throws {
        let fixedTerms = TermsOfUse(paymentAmountType: .fixed)
        let variableTerms = TermsOfUse(paymentAmountType: .variable)

        let fixedJSON = try encodeToSnakeCaseJSON(fixedTerms)
        let variableJSON = try encodeToSnakeCaseJSON(variableTerms)

        XCTAssertEqual(fixedJSON["payment_amount_type"] as? String, "FIXED")
        XCTAssertEqual(variableJSON["payment_amount_type"] as? String, "VARIABLE")
    }

    func testFormatPeriodUnit() throws {
        let dayJSON = try encodeToSnakeCaseJSON(PaymentSchedule(period: 1, periodUnit: .day))
        let weekJSON = try encodeToSnakeCaseJSON(PaymentSchedule(period: 1, periodUnit: .week))
        let monthJSON = try encodeToSnakeCaseJSON(PaymentSchedule(period: 1, periodUnit: .month))
        let yearJSON = try encodeToSnakeCaseJSON(PaymentSchedule(period: 1, periodUnit: .year))

        XCTAssertEqual(dayJSON["period_unit"] as? String, "DAY")
        XCTAssertEqual(weekJSON["period_unit"] as? String, "WEEK")
        XCTAssertEqual(monthJSON["period_unit"] as? String, "MONTH")
        XCTAssertEqual(yearJSON["period_unit"] as? String, "YEAR")
    }

    func testFormatDate() throws {
        let calendar = Calendar.current
        let testDate = calendar.date(from: DateComponents(year: 2025, month: 12, day: 25))!

        let termsOfUse = TermsOfUse(
            endDate: testDate,
            paymentAmountType: .fixed,
            startDate: testDate
        )

        let jsonDict = try encodeToSnakeCaseJSON(termsOfUse)

        XCTAssertEqual(jsonDict["start_date"] as? String, "2025-12-25")
        XCTAssertEqual(jsonDict["end_date"] as? String, "2025-12-25")
    }

    func testFormatDate_withNilDate() throws {
        let termsOfUse = TermsOfUse(paymentAmountType: .fixed)
        let jsonDict = try encodeToSnakeCaseJSON(termsOfUse)

        XCTAssertNil(jsonDict["start_date"])
        XCTAssertNil(jsonDict["end_date"])
    }

    // MARK: - Edge Cases

    func testDecimal_encoding() throws {
        let smallAmount = Decimal(string: "0.01")!
        let largeAmount = Decimal(string: "999999.99")!

        let termsOfUse = TermsOfUse(
            firstPaymentAmount: smallAmount,
            fixedPaymentAmount: largeAmount,
            paymentAmountType: .fixed
        )

        let json = try encodeToSnakeCaseJSON(termsOfUse)

        XCTAssertEqual(json["first_payment_amount"] as? Double, 0.01)
        XCTAssertEqual(json["fixed_payment_amount"] as? Double, 999999.99)
    }
}
