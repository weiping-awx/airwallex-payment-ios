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
            supportedCardSchemes: AWXCardBrand.allAvailable.map(\.rawValue),
            editingEventObserver: BeginEditingEventObserver(block: {}),
            reconfigureHandler: { _, _ in }
        )
        XCTAssertEqual(viewModel.textFieldType, .cardNumber)
        XCTAssertEqual(viewModel.supportedBrands, AWXCardBrand.allAvailable.map(\.brandType))
        XCTAssertEqual(viewModel.currentBrand, .unknown)
    }
    
    func testSupportedBrandsAndCurrentBrand() {
        let cardSchemes = [AWXCardBrand.unionPay, AWXCardBrand.discover, AWXCardBrand.mastercard]
            .map(\.rawValue)
        let viewModel = CardNumberTextFieldViewModel(
            supportedCardSchemes: cardSchemes,
            editingEventObserver: BeginEditingEventObserver(block: {}),
            reconfigureHandler: { _, _ in }
        )
        let allPossibleBrands = Set([AWXBrandType.unionPay, AWXBrandType.discover, AWXBrandType.mastercard])
        
        XCTAssertEqual(viewModel.currentBrand, .unknown)
        XCTAssertEqual(Set(viewModel.cardBrands), allPossibleBrands)// all possible candidates
        
        // brand not supported
        let textField = UITextField()
        _ = viewModel.textField(textField, shouldChangeCharactersIn: NSRange(location: 0, length: 0), replacementString: "4")
        XCTAssertEqual(viewModel.currentBrand, .unknown)
        XCTAssertEqual(viewModel.cardBrands, [])
        
        // card number with multiple possible brands
        _ = viewModel.textField(textField, shouldChangeCharactersIn: NSRange(location: 0, length: 1), replacementString: "6")
        XCTAssertEqual(viewModel.currentBrand, .discover)// most specific card
        XCTAssertEqual(Set(viewModel.cardBrands), [.unionPay, .discover])// supported candidates for prefix "6"
        
        // empty card number
        _ = viewModel.textField(textField, shouldChangeCharactersIn: NSRange(location: 0, length: 1), replacementString: "")
        XCTAssertEqual(viewModel.currentBrand, .unknown)
        XCTAssertEqual(Set(viewModel.cardBrands), allPossibleBrands)// all possible candidates
    }
}
