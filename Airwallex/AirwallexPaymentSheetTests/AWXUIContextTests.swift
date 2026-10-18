//
//  AWXUIContextTests.swift
//  PaymentTests
//
//  Created by Weiping Li on 2025/3/24.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
@testable import AirwallexPaymentSheet
import Foundation
import UIKit
import XCTest

@MainActor class AWXUIContextTests: XCTestCase {
    
    private var mockOneoffSession: Session!
    private var mockViewController: MockPaymentResultDelegate!
    private var mockCustomerId = "customer_id"
    private var mockClientSecret = "client_secret"
    private var mockIntentId = "intent_id"
    private var mockPaymentIntent: AWXPaymentIntent!
    
    override func setUpWithError() throws {
        try super.setUpWithError()
        mockPaymentIntent = AWXPaymentIntent()
        mockViewController = MockPaymentResultDelegate()
        
        mockPaymentIntent.customerId = mockCustomerId
        mockPaymentIntent.clientSecret = mockClientSecret
        mockPaymentIntent.id = mockIntentId
        mockPaymentIntent.currency = "AUD"
        mockPaymentIntent.amount = NSDecimalNumber(value: 1)
        mockOneoffSession = Session(paymentIntent: mockPaymentIntent, countryCode: "AU")
    }
    
    override func tearDown() {
        Palette.tintColor = nil
        super.tearDown()
    }
    
    func testLaunchPaymentViewHierarchyAssertion() {
        AWXUIContext.launchPayment(
            from: mockViewController,
            context: PaymentContext(session: mockOneoffSession, hostViewController: mockViewController),
            configuration: configuration(launchStyle: .push)
        )
        
        guard let error = mockViewController.error,
              case AWXUIContext.LaunchError.invalidViewHierarchy = error else {
            XCTFail("Expected AWXUIContext.LaunchError.invalidViewHierarchy, but get \(String(describing: mockViewController.error))")
            return
        }
    }
    
    func testLaunchPaymentPaymentIntentAssertionOneOffSession() {
        mockPaymentIntent.id = ""
        AWXUIContext.launchPayment(
            from: mockViewController,
            context: PaymentContext(session: mockOneoffSession, hostViewController: mockViewController),
            configuration: configuration(launchStyle: .push)
        )
        
        guard let error = mockViewController.error else {
            XCTFail("error not validated")
            return
        }
        
        guard case AWXUIContext.LaunchError.invalidSession(underlyingError: let underlyingError) = error,
              case Session.ValidationError.invalidPaymentIntent(_) = underlyingError else {
            XCTFail("Expected AWXUIContext.LaunchError.invalidPaymentIntent, but get \(error)")
            return
        }
    }
    
    func testLaunchPaymentPaymentIntentAssertionRecurringWithIntentSession() {
        mockPaymentIntent.currency = "ZZZ"
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .customerType)
        )
        AWXUIContext.launchPayment(
            from: mockViewController,
            context: PaymentContext(session: session, hostViewController: mockViewController),
            configuration: configuration(launchStyle: .push)
        )
        
        guard let error = mockViewController.error else {
            XCTFail("error not validated")
            return
        }
        
        guard case AWXUIContext.LaunchError.invalidSession(underlyingError: let underlyingError) = error,
              case Session.ValidationError.invalidData(_) = underlyingError else {
            XCTFail("Expected AWXUIContext.LaunchError.invalidPaymentIntent, but get \(error)")
            return
        }
    }
    
    func testLaunchPaymentCustomerIdAssertionRecurringSession() {
        mockPaymentIntent.customerId = nil
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .customerType)
        )
        AWXUIContext.launchPayment(
            from: mockViewController,
            context: PaymentContext(session: session, hostViewController: mockViewController),
            configuration: configuration(launchStyle: .push)
        )
        
        guard let error = mockViewController.error else {
            XCTFail("error not validated")
            return
        }
        
        guard case AWXUIContext.LaunchError.invalidSession(underlyingError: let underlyingError) = error,
              case Session.ValidationError.invalidCustomerId(_) = underlyingError else {
            XCTFail("Expected AWXUIContext.LaunchError.invalidCustomerId, but get \(error)")
            return
        }
    }
    
    func testLaunchPaymentCustomerIdAssertionRecurringWithIntentSession() {
        mockPaymentIntent.customerId = nil
        let recurringWithIntentSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .customerType)
        )
        AWXUIContext.launchPayment(
            from: mockViewController,
            context: PaymentContext(session: recurringWithIntentSession, hostViewController: mockViewController),
            configuration: configuration(launchStyle: .push)
        )
        
        guard let error = mockViewController.error else {
            XCTFail("error not validated")
            return
        }
        
        guard case AWXUIContext.LaunchError.invalidSession(underlyingError: let underlyingError) = error,
              case Session.ValidationError.invalidCustomerId(_) = underlyingError else {
            XCTFail("Expected AWXUIContext.LaunchError.invalidCustomerId, but get \(error)")
            return
        }
    }
    
    func testLaunchPaymentInvalidCardBrandAssertion() {
        AWXUIContext.launchPayment(
            from: mockViewController,
            context: PaymentContext(session: mockOneoffSession, hostViewController: mockViewController),
            configuration: configuration(
                launchStyle: .present,
                elementType: .addCard,
                supportedCardBrands: []
            )
        )
        
        guard let error = mockViewController.error else {
            XCTFail("error not validated")
            return
        }
        
        guard case AWXUIContext.LaunchError.invalidCardBrand = error else {
            XCTFail("Expected AWXUIContext.LaunchError.invalidCardBrand, but get \(error)")
            return
        }
    }
    
    func testLaunchPayment() {
        let configuration = configuration(
            launchStyle: .present,
            elementType: .addCard,
            paymentMethods: [AWXApplePayKey]
        )
        AWXUIContext.launchPayment(
            from: mockViewController,
            context: PaymentContext(session: mockOneoffSession, hostViewController: mockViewController),
            configuration: configuration
        )
        
        guard mockViewController.error == nil else {
            XCTFail("unexpected error: \(mockViewController.error!)")
            return
        }

        XCTAssertEqual(configuration.paymentMethods, [AWXApplePayKey])
    }
    
    func testLaunchCardPayment() {
        let configuration = configuration(launchStyle: .present, elementType: .addCard)
        AWXUIContext.launchPayment(
            from: mockViewController,
            context: PaymentContext(session: mockOneoffSession, hostViewController: mockViewController),
            configuration: configuration
        )
        
        guard mockViewController.error == nil else {
            XCTFail("unexpected error: \(mockViewController.error!)")
            return
        }
        
        XCTAssertNil(configuration.paymentMethods)
        XCTAssertFalse(configuration.hidePaymentConsents)
    }
    
    // MARK: - Configuration-based API Tests
    
    func testLaunchWithDefaultConfiguration() {
        let configuration = AWXUIContext.Configuration()
        configuration.launchStyle = .present
        
        AWXUIContext.launchPayment(
            from: mockViewController,
            context: PaymentContext(session: mockOneoffSession, hostViewController: mockViewController),
            configuration: configuration
        )
        
        XCTAssertNil(mockViewController.error, "unexpected error: \(String(describing: mockViewController.error))")
    }
    
    func testLaunchWithComponentCardEmptyBrands() {
        var configuration = AWXUIContext.Configuration()
        configuration.elementType = .component
        configuration.paymentMethodName = AWXCardKey
        configuration.supportedCardBrands = []
        configuration.launchStyle = .present
        
        AWXUIContext.launchPayment(
            from: mockViewController,
            context: PaymentContext(session: mockOneoffSession, hostViewController: mockViewController),
            configuration: configuration
        )
        
        guard let error = mockViewController.error,
              case AWXUIContext.LaunchError.invalidCardBrand = error else {
            XCTFail("Expected AWXUIContext.LaunchError.invalidCardBrand, but got \(String(describing: mockViewController.error))")
            return
        }
    }
    
    func testLaunchWithComponentCardInvalidBrands() {
        var configuration = AWXUIContext.Configuration()
        configuration.elementType = .component
        configuration.paymentMethodName = AWXCardKey
        configuration.supportedCardBrands = [AWXCardBrand(rawValue: "invalid_brand")]
        configuration.launchStyle = .present
        
        AWXUIContext.launchPayment(
            from: mockViewController,
            context: PaymentContext(session: mockOneoffSession, hostViewController: mockViewController),
            configuration: configuration
        )
        
        guard let error = mockViewController.error,
              case AWXUIContext.LaunchError.invalidCardBrand = error else {
            XCTFail("Expected AWXUIContext.LaunchError.invalidCardBrand, but got \(String(describing: mockViewController.error))")
            return
        }
    }
    
    func testLaunchWithComponentNilNameFallsBackToPaymentSheet() {
        var configuration = AWXUIContext.Configuration()
        configuration.elementType = .component
        configuration.paymentMethodName = nil
        configuration.launchStyle = .present
        
        AWXUIContext.launchPayment(
            from: mockViewController,
            context: PaymentContext(session: mockOneoffSession, hostViewController: mockViewController),
            configuration: configuration
        )
        
        XCTAssertNil(mockViewController.error, "unexpected error: \(String(describing: mockViewController.error))")
    }
    
    func testLaunchWithPushStyleWithoutNavController() {
        let configuration = AWXUIContext.Configuration()
        configuration.launchStyle = .push
        
        AWXUIContext.launchPayment(
            from: mockViewController,
            context: PaymentContext(session: mockOneoffSession, hostViewController: mockViewController),
            configuration: configuration
        )
        
        guard let error = mockViewController.error,
              case AWXUIContext.LaunchError.invalidViewHierarchy = error else {
            XCTFail("Expected AWXUIContext.LaunchError.invalidViewHierarchy, but got \(String(describing: mockViewController.error))")
            return
        }
    }
    
    func testLaunchWithComponentNonCardMethod() {
        var configuration = AWXUIContext.Configuration()
        configuration.elementType = .component
        configuration.paymentMethodName = AWXApplePayKey
        configuration.launchStyle = .present

        AWXUIContext.launchPayment(
            from: mockViewController,
            context: PaymentContext(session: mockOneoffSession, hostViewController: mockViewController),
            configuration: configuration
        )

        XCTAssertNil(mockViewController.error, "unexpected error: \(String(describing: mockViewController.error))")
    }

    // MARK: - Appearance Configuration Tests

    func testConfiguration_DefaultAppearance_HasDefaultTintColor() {
        let configuration = AWXUIContext.Configuration()
        let lightTraitCollection = UITraitCollection(userInterfaceStyle: .light)
        let darkTraitCollection = UITraitCollection(userInterfaceStyle: .dark)
        XCTAssertEqual(
            configuration.appearance.tintColor.resolvedColor(with: lightTraitCollection),
            UIColor.awxColor(.theme).resolvedColor(with: lightTraitCollection)
        )
        XCTAssertEqual(
            configuration.appearance.tintColor.resolvedColor(with: darkTraitCollection),
            UIColor.awxColor(.theme).resolvedColor(with: darkTraitCollection)
        )
    }

    func testConfiguration_CanSetCustomTintColor() {
        var configuration = AWXUIContext.Configuration()
        configuration.appearance.tintColor = .systemRed
        XCTAssertEqual(configuration.appearance.tintColor, .systemRed)
    }

    func testLaunchWithConfiguration_AppliesTintColorToPalette() {
        let customColor = UIColor.systemGreen
        var configuration = AWXUIContext.Configuration()
        configuration.appearance.tintColor = customColor
        configuration.launchStyle = .present

        AWXUIContext.launchPayment(
            from: mockViewController,
            context: PaymentContext(session: mockOneoffSession, hostViewController: mockViewController),
            configuration: configuration
        )

        XCTAssertNil(mockViewController.error, "unexpected error: \(String(describing: mockViewController.error))")
        XCTAssertEqual(Palette.tintColor, customColor)
    }

    private func configuration(
        launchStyle: AWXUIContext.LaunchStyle = .push,
        elementType: AWXUIContext.ElementType = .paymentSheet,
        paymentMethods: [String]? = nil,
        supportedCardBrands: [AWXCardBrand] = AWXCardBrand.allAvailable
    ) -> AWXUIContext.Configuration {
        let configuration = AWXUIContext.Configuration()
        configuration.launchStyle = launchStyle
        configuration.elementType = elementType
        configuration.paymentMethods = paymentMethods
        configuration.supportedCardBrands = supportedCardBrands
        return configuration
    }
}
