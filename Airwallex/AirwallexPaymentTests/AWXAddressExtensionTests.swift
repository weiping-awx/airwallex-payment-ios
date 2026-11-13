//
//  AWXAddressExtensionTests.swift
//  PaymentTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexPayment
import XCTest

/// Rule-driven validation smoke tests against `AddressRuleProvider.isValid(_:)`.
class AWXAddressExtensionTests: XCTestCase {

    private let ruleProvider = AddressRuleProvider()

    private func address(
        countryCode: String?,
        street: String? = "1 Main St",
        state: String? = "",
        city: String? = "Sydney",
        postcode: String? = ""
    ) -> Address {
        Address(
            countryCode: countryCode,
            state: state,
            city: city,
            street: street,
            postcode: postcode
        )
    }

    func testIsValid_AUWithValidSubKeyAndPostcode() {
        let valid = address(countryCode: "AU", state: "NSW", postcode: "2060")
        XCTAssertTrue(ruleProvider.isValid(valid))
    }

    func testIsValid_AURejectsBadPostcodeAndBadState() {
        XCTAssertFalse(
            ruleProvider.isValid(address(countryCode: "AU", state: "Bogus", postcode: "2060")),
            "dropdown state must map to an option"
        )
        XCTAssertFalse(
            ruleProvider.isValid(address(countryCode: "AU", state: "NSW", postcode: "abc")),
            "postcode must match the country regex"
        )
    }

    func testIsValid_HKAcceptsMissingPostcode() {
        let valid = address(countryCode: "HK", state: "Kowloon", city: "Tsim Sha Tsui", postcode: nil)
        XCTAssertTrue(ruleProvider.isValid(valid), "HK rule has no postcode field")
    }

    func testIsValid_GBAcceptsMissingState() {
        let valid = address(countryCode: "GB", state: nil, city: "London", postcode: "EC1Y 8SY")
        XCTAssertTrue(ruleProvider.isValid(valid), "GB rule has no state field")
    }

    func testIsValid_RejectsMissingCountry() {
        XCTAssertFalse(ruleProvider.isValid(address(countryCode: nil)))
        XCTAssertFalse(ruleProvider.isValid(address(countryCode: "ZZ")))
    }
}
