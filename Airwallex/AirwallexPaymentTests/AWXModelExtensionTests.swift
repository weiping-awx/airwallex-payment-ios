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
    func testCardInitializer() {
        let name = "John Doe"
        let cardNumber = "4111111111111111"
        let expiryMonth = "4"
        let expiryYear = "25"
        let cvc = "123"

        let card = Card(
            number: cardNumber,
            expiryMonth: expiryMonth,
            expiryYear: expiryYear,
            cvc: cvc,
            name: name
        )

        XCTAssertEqual(card.name, name, "Card name does not match.")
        XCTAssertEqual(card.number, "4111111111111111", "Card number does not match.")
        XCTAssertEqual(card.expiryMonth, "4", "Expiry month does not match.")
        XCTAssertEqual(card.expiryYear, "2025", "Expiry year does not match.")
        XCTAssertEqual(card.cvc, cvc, "CVC does not match.")
    }

    func testCardBrandAll() {
        let expectedBrands: [CardBrand] = [
            .visa,
            .mastercard,
            .amex,
            .JCB,
            .dinersClub,
            .discover,
            .unionPay,
            .maestro
        ]
        XCTAssertEqual(CardBrand.allAvailable, expectedBrands, "Card brands do not match the expected values.")
    }

    func testCardResolvedBrandAndDisplayBrandName() {
        XCTAssertEqual(Card(bin: "560000", brand: "mastercard").resolvedBrand, .maestro)
        XCTAssertEqual(Card(bin: "670000", brand: "Mastercard").resolvedBrand, .maestro)
        XCTAssertEqual(Card(bin: "510000", brand: "mastercard").resolvedBrand, .mastercard)
        XCTAssertEqual(Card(bin: "560000", brand: "visa").resolvedBrand, .visa)
        XCTAssertEqual(Card(brand: "american express").resolvedBrand, .amex)
        XCTAssertEqual(Card(brand: "union pay").resolvedBrand, .unionPay)
        XCTAssertEqual(Card(brand: "diners club international").resolvedBrand, .dinersClub)
        XCTAssertEqual(Card().resolvedBrand, CardBrand(rawValue: ""))

        XCTAssertEqual(Card(bin: "560000", brand: "mastercard").displayBrandName, "Maestro")
        XCTAssertEqual(Card(brand: "union pay").displayBrandName, "Union Pay")
        XCTAssertEqual(Card(brand: "american express").displayBrandName, "American Express")
        XCTAssertEqual(Card(brand: "diners club international").displayBrandName, "Diners Club International")
        XCTAssertEqual(Card(brand: "visa").displayBrandName, "Visa")
        XCTAssertNil(Card().displayBrandName)
        XCTAssertNil(Card(brand: "").displayBrandName)
    }
}
