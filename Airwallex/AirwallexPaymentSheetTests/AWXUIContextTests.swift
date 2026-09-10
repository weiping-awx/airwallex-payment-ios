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
        
        AWXAPIClientConfiguration.shared().clientSecret = mockClientSecret
    }
    
    override func tearDown() {
        AWXAPIClientConfiguration.shared().clientSecret = nil
        AWXTheme.shared().tintColor = nil
        super.tearDown()
    }
    
    func testLaunchPaymentViewHierarchyAssertion() {
        AWXUIContext.launchPayment(
            from: mockViewController,
            session: mockOneoffSession,
            launchStyle: .push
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
            session: mockOneoffSession,
            launchStyle: .push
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
            session: session,
            launchStyle: .push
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
            session: session,
            launchStyle: .push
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
            session: recurringWithIntentSession,
            launchStyle: .push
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
        AWXUIContext.launchCardPayment(
            from: mockViewController,
            session: mockOneoffSession,
            supportedBrands: [],
            launchStyle: .present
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
    
    func testLaunchPaymentInvalidMethodFilterAssertion() {
        AWXUIContext.launchPayment(
            from: mockViewController,
            session: mockOneoffSession,
            filterBy: [],
            launchStyle: .present
        )
        
        guard let error = mockViewController.error else {
            XCTFail("error not validated")
            return
        }
        
        guard case AWXUIContext.LaunchError.invalidMethodFilter = error else {
            XCTFail("Expected AWXUIContext.LaunchError.invalidMethodFilter, but get \(error)")
            return
        }
    }
    
    func testLaunchPayment() {
        AWXUIContext.launchPayment(
            from: mockViewController,
            session: mockOneoffSession,
            filterBy: [AWXApplePayKey],
            launchStyle: .present
        )
        
        guard mockViewController.error == nil else {
            XCTFail("unexpected error: \(mockViewController.error!)")
            return
        }

        XCTAssert(mockOneoffSession.paymentMethods?.count == 1 && mockOneoffSession.paymentMethods?.first == AWXApplePayKey)
    }
    
    func testLaunchCardPayment() {
        AWXUIContext.launchCardPayment(
            from: mockViewController,
            session: mockOneoffSession,
            launchStyle: .present
        )
        
        guard mockViewController.error == nil else {
            XCTFail("unexpected error: \(mockViewController.error!)")
            return
        }
        
        XCTAssertNil(mockOneoffSession.paymentMethods)
        XCTAssertFalse(mockOneoffSession.hidePaymentConsents)
    }
    
    // MARK: - Configuration-based API Tests
    
    func testLaunchWithDefaultConfiguration() {
        let configuration = AWXUIContext.Configuration()
        configuration.launchStyle = .present
        
        AWXUIContext.launchPayment(
            from: mockViewController,
            session: mockOneoffSession,
            configuration: configuration
        )
        
        XCTAssertNil(mockViewController.error, "unexpected error: \(String(describing: mockViewController.error))")
    }
    
    func testLaunchWithComponentCardEmptyBrands() {
        let configuration = AWXUIContext.Configuration()
        configuration.elementType = .component
        configuration.paymentMethodName = AWXCardKey
        configuration.supportedCardBrands = []
        configuration.launchStyle = .present
        
        AWXUIContext.launchPayment(
            from: mockViewController,
            session: mockOneoffSession,
            configuration: configuration
        )
        
        guard let error = mockViewController.error,
              case AWXUIContext.LaunchError.invalidCardBrand = error else {
            XCTFail("Expected AWXUIContext.LaunchError.invalidCardBrand, but got \(String(describing: mockViewController.error))")
            return
        }
    }
    
    func testLaunchWithComponentCardInvalidBrands() {
        let configuration = AWXUIContext.Configuration()
        configuration.elementType = .component
        configuration.paymentMethodName = AWXCardKey
        configuration.supportedCardBrands = [AWXCardBrand(rawValue: "invalid_brand")]
        configuration.launchStyle = .present
        
        AWXUIContext.launchPayment(
            from: mockViewController,
            session: mockOneoffSession,
            configuration: configuration
        )
        
        guard let error = mockViewController.error,
              case AWXUIContext.LaunchError.invalidCardBrand = error else {
            XCTFail("Expected AWXUIContext.LaunchError.invalidCardBrand, but got \(String(describing: mockViewController.error))")
            return
        }
    }
    
    func testLaunchWithComponentNilNameFallsBackToPaymentSheet() {
        let configuration = AWXUIContext.Configuration()
        configuration.elementType = .component
        configuration.paymentMethodName = nil
        configuration.launchStyle = .present
        
        AWXUIContext.launchPayment(
            from: mockViewController,
            session: mockOneoffSession,
            configuration: configuration
        )
        
        XCTAssertNil(mockViewController.error, "unexpected error: \(String(describing: mockViewController.error))")
    }
    
    func testLaunchWithPushStyleWithoutNavController() {
        let configuration = AWXUIContext.Configuration()
        configuration.launchStyle = .push
        
        AWXUIContext.launchPayment(
            from: mockViewController,
            session: mockOneoffSession,
            configuration: configuration
        )
        
        guard let error = mockViewController.error,
              case AWXUIContext.LaunchError.invalidViewHierarchy = error else {
            XCTFail("Expected AWXUIContext.LaunchError.invalidViewHierarchy, but got \(String(describing: mockViewController.error))")
            return
        }
    }
    
    func testLaunchWithComponentNonCardMethod() {
        let configuration = AWXUIContext.Configuration()
        configuration.elementType = .component
        configuration.paymentMethodName = AWXApplePayKey
        configuration.launchStyle = .present

        AWXUIContext.launchPayment(
            from: mockViewController,
            session: mockOneoffSession,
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
        let configuration = AWXUIContext.Configuration()
        configuration.appearance.tintColor = .systemRed
        XCTAssertEqual(configuration.appearance.tintColor, .systemRed)
    }

    func testConfiguration_IsCreatedByLegacyAPI_DefaultsToFalse() {
        let configuration = AWXUIContext.Configuration()
        XCTAssertFalse(configuration.isCreatedByLegacyAPI)
    }

    func testLaunchWithConfiguration_AppliesTintColorToTheme() {
        let customColor = UIColor.systemGreen
        let configuration = AWXUIContext.Configuration()
        configuration.appearance.tintColor = customColor
        configuration.launchStyle = .present

        AWXUIContext.launchPayment(
            from: mockViewController,
            session: mockOneoffSession,
            configuration: configuration
        )

        XCTAssertNil(mockViewController.error, "unexpected error: \(String(describing: mockViewController.error))")
        XCTAssertEqual(AWXTheme.shared().tintColor, customColor)
    }

    func testLegacyLaunch_DoesNotOverrideThemeTintColor() {
        let customColor = UIColor.systemOrange
        AWXTheme.shared().tintColor = customColor

        AWXUIContext.launchPayment(
            from: mockViewController,
            session: mockOneoffSession,
            filterBy: [AWXApplePayKey],
            launchStyle: .present
        )

        XCTAssertNil(mockViewController.error, "unexpected error: \(String(describing: mockViewController.error))")
        XCTAssertEqual(AWXTheme.shared().tintColor, customColor, "Legacy API should not override AWXTheme.shared().tintColor")
    }

    func testLegacyCardLaunch_DoesNotOverrideThemeTintColor() {
        let customColor = UIColor.systemOrange
        AWXTheme.shared().tintColor = customColor

        AWXUIContext.launchCardPayment(
            from: mockViewController,
            session: mockOneoffSession,
            launchStyle: .present
        )

        XCTAssertNil(mockViewController.error, "unexpected error: \(String(describing: mockViewController.error))")
        XCTAssertEqual(AWXTheme.shared().tintColor, customColor, "Legacy card API should not override AWXTheme.shared().tintColor")
    }
}
