//
//  UIImageNamedBundleTests.swift
//  AirwallexPaymentSheetTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCoreSwift
@testable import AirwallexPaymentSheet
import Testing
import UIKit

@Suite
struct UIImageNamedBundleTests {
    @Test func loadsExistingImageFromBundle() throws {
        let image = try #require(UIImage(named: "down", in: .paymentSheet))
        let expected = try #require(UIImage(named: "down", in: .paymentSheet, compatibleWith: nil))
        #expect(image.size == expected.size)
    }

    @Test func returnsNilForMissingImageInBundle() {
        #expect(UIImage(named: "nonexistent_image_asset", in: .paymentSheet) == nil)
    }

    @Test func returnsNilForMissingImageInNilBundle() {
        #expect(UIImage(named: "nonexistent_image_asset", in: nil) == nil)
    }
}
