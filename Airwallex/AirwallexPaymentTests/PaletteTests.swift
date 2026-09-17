//
//  PaletteTests.swift
//  PaymentTests
//
//  Created by Weiping Li on 2025/3/26.
//  Copyright © 2025 Airwallex. All rights reserved.
//

@testable import AirwallexPayment
import UIKit
import XCTest

class PaletteTests: XCTestCase {

    override func tearDown() {
        Palette.tintColor = nil
        super.tearDown()
    }

    func testThemeColorUpdate() {
        let newTintColor = UIColor(hex: "#123456")
        Palette.tintColor = newTintColor

        let updatedThemeColor = Palette.SemanticColor.theme.color
        XCTAssertEqual(updatedThemeColor.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)), newTintColor)
        XCTAssertEqual(updatedThemeColor.resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark)),
                       newTintColor.interpolates(with: .white, fraction: 30/70.0))
    }

    func testDynamicLightAndDarkColor() {
        let color = UIColor(dynamicLightColor: .red, darkColor: .blue)
        XCTAssertEqual(color.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)), .red)
        XCTAssertEqual(color.resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark)), .blue)
    }
}
