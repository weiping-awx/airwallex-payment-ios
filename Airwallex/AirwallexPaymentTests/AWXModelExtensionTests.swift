//
//  AWXModelExtensionTests.swift
//  PaymentTests
//
//  Created by Weiping Li on 2025/3/26.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
import UIKit
import XCTest

class AWXModelExtensionTests: XCTestCase {
    func testSupportedBrands() {
        let expectedBrands: [AWXBrandType] = [.visa, .mastercard, .amex, .unionPay, .JCB, .dinersClub, .discover, .maestro]
        XCTAssertEqual(AWXBrandType.allAvailable, expectedBrands, "Supported brands do not match the expected values.")
    }
    
    func testAWXCardInitializer() {
        let name = "John Doe"
        let cardNumber = "4111 1111 1111 1111"
        let expiryMonth = "4"
        let expiryYear = "2025"
        let cvc = "123"
        
        let card = AWXCard(
            name: name,
            cardNumber: cardNumber,
            expiryMonth: expiryMonth,
            expiryYear: expiryYear,
            cvc: cvc
        )
        
        XCTAssertEqual(card.name, name, "Card name does not match.")
        XCTAssertEqual(card.number, "4111111111111111", "Card number does not match.")
        XCTAssertEqual(card.expiryMonth, "4", "Expiry month does not match.")
        XCTAssertEqual(card.expiryYear, "2025", "Expiry year does not match.")
        XCTAssertEqual(card.cvc, cvc, "CVC does not match.")
    }
    
    func testAWXCardBrandAll() {
        let expectedBrands: [AWXCardBrand] = [
            .visa,
            .mastercard,
            .amex,
            .JCB,
            .dinersClub,
            .discover,
            .unionPay,
            .maestro
        ]
        XCTAssertEqual(AWXCardBrand.allAvailable, expectedBrands, "Card brands do not match the expected values.")
    }
}
