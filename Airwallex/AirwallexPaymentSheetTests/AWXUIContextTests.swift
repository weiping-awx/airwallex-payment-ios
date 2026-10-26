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
        XCTAssertThrowsError(
            try present(session: mockOneoffSession, configuration: configuration(), style: .push)
        ) { error in
            guard case PaymentSheet.LaunchError.invalidViewHierarchy = error else {
                XCTFail("Expected PaymentSheet.LaunchError.invalidViewHierarchy, but get \(error)")
                return
            }
        }
    }

    func testLaunchPaymentPaymentIntentAssertionOneOffSession() {
        mockPaymentIntent.id = ""
        XCTAssertThrowsError(
            try present(session: mockOneoffSession, configuration: configuration(), style: .push)
        ) { error in
            guard case PaymentSheet.LaunchError.invalidSession(underlyingError: let underlyingError) = error,
                  case Session.ValidationError.invalidPaymentIntent(_) = underlyingError else {
                XCTFail("Expected PaymentSheet.LaunchError.invalidPaymentIntent, but get \(error)")
                return
            }
        }
    }

    func testLaunchPaymentPaymentIntentAssertionRecurringWithIntentSession() {
        mockPaymentIntent.currency = "ZZZ"
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .customer)
        )
        XCTAssertThrowsError(
            try present(session: session, configuration: configuration(), style: .push)
        ) { error in
            guard case PaymentSheet.LaunchError.invalidSession(underlyingError: let underlyingError) = error,
                  case Session.ValidationError.invalidData(_) = underlyingError else {
                XCTFail("Expected PaymentSheet.LaunchError.invalidPaymentIntent, but get \(error)")
                return
            }
        }
    }

    func testLaunchPaymentCustomerIdAssertionRecurringSession() {
        mockPaymentIntent.customerId = nil
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .customer)
        )
        XCTAssertThrowsError(
            try present(session: session, configuration: configuration(), style: .push)
        ) { error in
            guard case PaymentSheet.LaunchError.invalidSession(underlyingError: let underlyingError) = error,
                  case Session.ValidationError.invalidCustomerId(_) = underlyingError else {
                XCTFail("Expected PaymentSheet.LaunchError.invalidCustomerId, but get \(error)")
                return
            }
        }
    }

    func testLaunchPaymentCustomerIdAssertionRecurringWithIntentSession() {
        mockPaymentIntent.customerId = nil
        let recurringWithIntentSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .customer)
        )
        XCTAssertThrowsError(
            try present(session: recurringWithIntentSession, configuration: configuration(), style: .push)
        ) { error in
            guard case PaymentSheet.LaunchError.invalidSession(underlyingError: let underlyingError) = error,
                  case Session.ValidationError.invalidCustomerId(_) = underlyingError else {
                XCTFail("Expected PaymentSheet.LaunchError.invalidCustomerId, but get \(error)")
                return
            }
        }
    }

    func testLaunchPaymentInvalidCardBrandAssertion() {
        XCTAssertThrowsError(
            try present(
                session: mockOneoffSession,
                configuration: configuration(elementType: .addCard, supportedCardBrands: []),
                style: .present
            )
        ) { error in
            guard case PaymentSheet.LaunchError.invalidCardBrand = error else {
                XCTFail("Expected PaymentSheet.LaunchError.invalidCardBrand, but get \(error)")
                return
            }
        }
    }

    func testLaunchPayment() throws {
        let configuration = configuration(elementType: .addCard, paymentMethods: [PaymentMethodKeys.applePay])
        try present(session: mockOneoffSession, configuration: configuration, style: .present)
        XCTAssertEqual(configuration.paymentMethods, [PaymentMethodKeys.applePay])
    }

    func testLaunchCardPayment() throws {
        let configuration = configuration(elementType: .addCard)
        try present(session: mockOneoffSession, configuration: configuration, style: .present)
        XCTAssertNil(configuration.paymentMethods)
        XCTAssertFalse(configuration.hidePaymentConsents)
    }

    func testLaunchWithDefaultConfiguration() throws {
        try present(session: mockOneoffSession, configuration: PaymentSheet.Configuration(), style: .present)
    }

    func testLaunchWithComponentCardEmptyBrands() {
        let configuration = PaymentSheet.Configuration()
        configuration.elementType = .component
        configuration.paymentMethodName = PaymentMethodKeys.card
        configuration.supportedCardBrands = []

        XCTAssertThrowsError(
            try present(session: mockOneoffSession, configuration: configuration, style: .present)
        ) { error in
            guard case PaymentSheet.LaunchError.invalidCardBrand = error else {
                XCTFail("Expected PaymentSheet.LaunchError.invalidCardBrand, but got \(error)")
                return
            }
        }
    }

    func testLaunchWithComponentCardInvalidBrands() {
        let configuration = PaymentSheet.Configuration()
        configuration.elementType = .component
        configuration.paymentMethodName = PaymentMethodKeys.card
        configuration.supportedCardBrands = [AWXCardBrand(rawValue: "invalid_brand")]

        XCTAssertThrowsError(
            try present(session: mockOneoffSession, configuration: configuration, style: .present)
        ) { error in
            guard case PaymentSheet.LaunchError.invalidCardBrand = error else {
                XCTFail("Expected PaymentSheet.LaunchError.invalidCardBrand, but got \(error)")
                return
            }
        }
    }

    func testLaunchWithComponentNilNameFallsBackToPaymentSheet() throws {
        let configuration = PaymentSheet.Configuration()
        configuration.elementType = .component
        configuration.paymentMethodName = nil
        try present(session: mockOneoffSession, configuration: configuration, style: .present)
    }

    func testLaunchWithPushStyleWithoutNavController() {
        XCTAssertThrowsError(
            try present(session: mockOneoffSession, configuration: PaymentSheet.Configuration(), style: .push)
        ) { error in
            guard case PaymentSheet.LaunchError.invalidViewHierarchy = error else {
                XCTFail("Expected PaymentSheet.LaunchError.invalidViewHierarchy, but got \(error)")
                return
            }
        }
    }

    func testLaunchWithComponentNonCardMethod() throws {
        let configuration = PaymentSheet.Configuration()
        configuration.elementType = .component
        configuration.paymentMethodName = PaymentMethodKeys.applePay
        try present(session: mockOneoffSession, configuration: configuration, style: .present)
    }

    func testSecondPresentWhileOnScreenThrows() throws {
        let configuration = PaymentSheet.Configuration()
        let sheet = PaymentSheet(
            context: try PaymentContext(session: mockOneoffSession, hostViewController: mockViewController),
            configuration: configuration
        ) { _, _ in }
        try sheet.launch(style: .present)
        XCTAssertThrowsError(try sheet.launch(style: .present)) { error in
            guard case PaymentSheet.LaunchError.alreadyPresented = error else {
                XCTFail("Expected PaymentSheet.LaunchError.alreadyPresented, but got \(error)")
                return
            }
        }
    }

    func testConfiguration_DefaultAppearance_HasDefaultTintColor() {
        let configuration = PaymentSheet.Configuration()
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
        let configuration = PaymentSheet.Configuration()
        configuration.appearance.tintColor = .systemRed
        XCTAssertEqual(configuration.appearance.tintColor, .systemRed)
    }

    func testLaunchWithConfiguration_AppliesTintColorToPalette() throws {
        let customColor = UIColor.systemGreen
        let configuration = PaymentSheet.Configuration()
        configuration.appearance.tintColor = customColor
        try present(session: mockOneoffSession, configuration: configuration, style: .present)
        XCTAssertEqual(Palette.tintColor, customColor)
    }

    private func present(
        session: Session,
        configuration: PaymentSheet.Configuration,
        style: PaymentSheet.LaunchStyle
    ) throws {
        let sheet = PaymentSheet(
            context: try PaymentContext(session: session, hostViewController: mockViewController),
            configuration: configuration
        ) { [weak self] _, result in
            self?.mockViewController.record(result)
        }
        try sheet.launch(style: style)
    }

    private func configuration(
        elementType: PaymentSheet.ElementType = .paymentSheet,
        paymentMethods: [String]? = nil,
        supportedCardBrands: [AWXCardBrand] = AWXCardBrand.allAvailable
    ) -> PaymentSheet.Configuration {
        let configuration = PaymentSheet.Configuration()
        configuration.elementType = elementType
        configuration.paymentMethods = paymentMethods
        configuration.supportedCardBrands = supportedCardBrands
        return configuration
    }
}
