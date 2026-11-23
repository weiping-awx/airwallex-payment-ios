//
//  BlockValidatorTests.swift
//  PaymentTests
//
//  Created by Weiping Li on 2025/4/2.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
@testable import AirwallexPaymentSheet
import XCTest

class BlockValidatorTests: XCTestCase {

    var validator: BlockValidator!
    override func setUp() {
        super.setUp()
        validator = BlockValidator { input throws(AirwallexError) in
            guard let input = input, !input.isEmpty else {
                throw AirwallexError(code: .invalidUserInput, message: "Input required")
            }
        }
    }

    func testValidateUserInput_withValidInput_shouldNotThrowError() {
        XCTAssertNoThrow(try validator.validateUserInput("Valid Input"))
    }

    func testValidateUserInput_withNilInput_shouldThrowError() {
        XCTAssertThrowsError(try validator.validateUserInput(nil)) { error in
            XCTAssertEqual((error as? AirwallexError)?.code, .invalidUserInput)
        }
    }

    func testValidateUserInput_withEmptyInput_shouldThrowError() {
        XCTAssertThrowsError(try validator.validateUserInput("")) { error in
            XCTAssertEqual((error as? AirwallexError)?.code, .invalidUserInput)
        }
    }
}
