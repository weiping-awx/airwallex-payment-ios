//
//  ApplePayTests.swift
//  AirwallexCoreSwiftTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCoreSwift
import PassKit
import XCTest

final class ApplePayTests: XCTestCase {
    func testInitWithMerchantIdentifier() {
        let identifier = "merchantIdentifier"
        let options = ApplePayOptions(merchantIdentifier: identifier)

        XCTAssertEqual(options.merchantIdentifier, identifier)
        XCTAssertEqual(options.requiredBillingContactFields, [])
        XCTAssertNil(options.totalPriceLabel)
        XCTAssertNil(options.supportedCountries)
        XCTAssertNil(options.additionalPaymentSummaryItems)
        XCTAssertEqual(
            ApplePayOptions.defaultSupportedNetworks,
            [.visa, .masterCard, .chinaUnionPay, .amex, .discover, .JCB, .maestro]
        )
        XCTAssertEqual(options.supportedNetworks, ApplePayOptions.defaultSupportedNetworks)
        XCTAssertEqual(options.merchantCapabilities, [.threeDSecure, .emv, .debit, .credit])
    }
}
