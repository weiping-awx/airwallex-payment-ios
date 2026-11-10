//
//  BasePaymentSectionControllerTests.swift
//  AirwallexPaymentSheetTests
//
//  Created by Weiping Li on 2025/4/14.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
import AirwallexCoreSwift
@testable import AirwallexPaymentSheet
import UIKit
import XCTest

@MainActor class BasePaymentSectionControllerTests: XCTestCase {
    var mockShippingInfo: ContactInfo!
    var mockManager: CollectionViewManager<PaymentSectionType, String, MockPaymentSectionProvider>!
    var mockSectionProvider: MockPaymentSectionProvider!
    var mockMethodProvider: MockMethodProvider!
    var mockViewController: MockPaymentResultDelegate!
    
    override func setUp() {
        super.setUp()
        mockViewController = MockPaymentResultDelegate()
        mockMethodProvider = MockMethodProvider(methods: [], consents: [])
        mockSectionProvider = MockPaymentSectionProvider(methodProvider: mockMethodProvider)
      
        // AU is a dropdown-state country and validates postcode as `\d{4}`.
        // A matching postcode makes AddressRuleProvider.isValid return true.
        installShippingInfo(ContactInfo(
            firstName: "John",
            lastName: "Appleseed",
            email: "abc@123.com",
            phoneNumber: "1234567890",
            address: Address(
                countryCode: "AU",
                state: "NSW",
                city: "city",
                street: "street",
                postcode: "2060"
            )
        ))

        mockManager = CollectionViewManager(
            sectionProvider: mockSectionProvider
        )
        let collectionView = mockManager.collectionView
        collectionView?.frame = mockViewController.view.bounds
        mockViewController.view.addSubview(mockManager.collectionView)
        collectionView?.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    }

    /// Stores `info` and rebuilds the session billing from it.
    /// `ContactInfo` is a value, so later edits must go through this method.
    func installShippingInfo(_ info: ContactInfo) {
        mockShippingInfo = info
        let current = mockMethodProvider.session
        mockMethodProvider.session = Session(
            paymentIntent: current.paymentIntent ?? PaymentIntent(id: "int_test", status: .requiresPaymentMethod),
            countryCode: current.countryCode,
            applePayOptions: current.applePayOptions,
            autoCapture: current.autoCapture,
            billing: info,
            lang: current.lang,
            paymentConsentOptions: current.paymentConsentOptions,
            returnURL: current.returnURL
        )
    }
}
