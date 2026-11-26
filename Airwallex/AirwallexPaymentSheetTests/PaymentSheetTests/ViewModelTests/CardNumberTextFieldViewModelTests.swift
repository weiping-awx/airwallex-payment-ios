//
//  CardNumberTextFieldViewModelTests.swift
//  AirwallexPaymentSheetTests
//
//  Created by Weiping Li on 2025/4/22.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPaymentSheet
import UIKit
import XCTest

class CardNumberTextFieldViewModelTests: XCTestCase {
    
    func testInit() {
        let viewModel = CardNumberTextFieldViewModel(
            supportedCardSchemes: CardBrand.allAvailable,
            editingEventObserver: BeginEditingEventObserver(block: {}),
            reconfigureHandler: { _, _ in }
        )
        XCTAssertEqual(viewModel.textFieldType, .cardNumber)
        XCTAssertEqual(viewModel.supportedBrands, CardBrand.allAvailable)
        XCTAssertEqual(viewModel.currentBrand, CardBrand(rawValue: ""))
    }
    
    func testSupportedBrandsAndCurrentBrand() {
        let cardSchemes: [CardBrand] = [.unionPay, .discover, .mastercard]
        let viewModel = CardNumberTextFieldViewModel(
            supportedCardSchemes: cardSchemes,
            editingEventObserver: BeginEditingEventObserver(block: {}),
            reconfigureHandler: { _, _ in }
        )
        let allPossibleBrands = Set([CardBrand.unionPay, CardBrand.discover, CardBrand.mastercard])
        
        XCTAssertEqual(viewModel.currentBrand, CardBrand(rawValue: ""))
        XCTAssertEqual(Set(viewModel.cardBrands), allPossibleBrands)// all possible candidates
        
        // brand not supported
        let textField = UITextField()
        _ = viewModel.textField(textField, shouldChangeCharactersIn: NSRange(location: 0, length: 0), replacementString: "4")
        XCTAssertEqual(viewModel.currentBrand, CardBrand(rawValue: ""))
        XCTAssertEqual(viewModel.cardBrands, [])
        
        // card number with multiple possible brands
        _ = viewModel.textField(textField, shouldChangeCharactersIn: NSRange(location: 0, length: 1), replacementString: "6")
        XCTAssertEqual(viewModel.currentBrand, .discover)// most specific card
        XCTAssertEqual(Set(viewModel.cardBrands), [.unionPay, .discover])// supported candidates for prefix "6"
        
        // empty card number
        _ = viewModel.textField(textField, shouldChangeCharactersIn: NSRange(location: 0, length: 1), replacementString: "")
        XCTAssertEqual(viewModel.currentBrand, CardBrand(rawValue: ""))
        XCTAssertEqual(Set(viewModel.cardBrands), allPossibleBrands)// all possible candidates
    }
}
