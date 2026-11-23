//
//  PaymentSheetTests.swift
//  AirwallexPaymentSheetTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
@testable import AirwallexPaymentSheet
import Foundation
import Testing
import UIKit

@MainActor
@Suite
struct PaymentSheetTests {
    @Test func launchPaymentViewHierarchyAssertion() throws {
        let fixture = makeFixture()
        let error = #expect(throws: AirwallexError.self) {
            try present(session: fixture.session, host: fixture.host, configuration: configuration(), style: .push)
        }
        #expect(error?.code == .invalidViewHierarchy)
    }

    @Test func launchPaymentPaymentIntentAssertionOneOffSession() throws {
        let fixture = makeFixture()
        fixture.session.paymentIntent = fixture.intent.with(id: "")
        let error = #expect(throws: AirwallexError.self) {
            try present(session: fixture.session, host: fixture.host, configuration: configuration(), style: .push)
        }
        #expect(error?.code == .invalidPaymentIntent)
    }

    @Test func launchPaymentPaymentIntentAssertionRecurringWithIntentSession() throws {
        let fixture = makeFixture()
        let intent = fixture.intent.with(currency: "ZZZ")
        let session = Session(
            paymentIntent: intent,
            countryCode: "AU",
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .customer)
        )
        let error = #expect(throws: AirwallexError.self) {
            try present(session: session, host: fixture.host, configuration: configuration(), style: .push)
        }
        #expect(error?.code == .invalidSession)
    }

    @Test func launchPaymentCustomerIdAssertionRecurringSession() throws {
        let fixture = makeFixture()
        let intent = fixture.intent.with(clearCustomerId: true)
        let session = Session(
            paymentIntent: intent,
            countryCode: "AU",
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .customer)
        )
        let error = #expect(throws: AirwallexError.self) {
            try present(session: session, host: fixture.host, configuration: configuration(), style: .push)
        }
        #expect(error?.code == .invalidCustomerId)
    }

    @Test func launchPaymentCustomerIdAssertionRecurringWithIntentSession() throws {
        let fixture = makeFixture()
        let intent = fixture.intent.with(clearCustomerId: true)
        let session = Session(
            paymentIntent: intent,
            countryCode: "AU",
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .customer)
        )
        let error = #expect(throws: AirwallexError.self) {
            try present(session: session, host: fixture.host, configuration: configuration(), style: .push)
        }
        #expect(error?.code == .invalidCustomerId)
    }

    @Test func launchPaymentInvalidCardBrandAssertion() throws {
        let fixture = makeFixture()
        let error = #expect(throws: AirwallexError.self) {
            try present(
                session: fixture.session,
                host: fixture.host,
                configuration: configuration(elementType: .addCard, supportedCardBrands: []),
                style: .present
            )
        }
        #expect(error?.code == .invalidConfiguration)
    }

    @Test func launchPayment() throws {
        let fixture = makeFixture()
        let configuration = configuration(elementType: .addCard, paymentMethods: [PaymentMethodKeys.applePay])
        try present(session: fixture.session, host: fixture.host, configuration: configuration, style: .present)
        #expect(configuration.paymentMethods == [PaymentMethodKeys.applePay])
    }

    @Test func launchCardPayment() throws {
        let fixture = makeFixture()
        let configuration = configuration(elementType: .addCard)
        try present(session: fixture.session, host: fixture.host, configuration: configuration, style: .present)
        #expect(configuration.paymentMethods == nil)
        #expect(configuration.hidePaymentConsents == false)
    }

    @Test func launchWithDefaultConfiguration() throws {
        let fixture = makeFixture()
        try present(session: fixture.session, host: fixture.host, configuration: PaymentSheet.Configuration(), style: .present)
    }

    @Test func launchWithComponentCardEmptyBrands() throws {
        let fixture = makeFixture()
        var configuration = PaymentSheet.Configuration()
        configuration.elementType = .component
        configuration.paymentMethodName = PaymentMethodKeys.card
        configuration.supportedCardBrands = []

        let error = #expect(throws: AirwallexError.self) {
            try present(session: fixture.session, host: fixture.host, configuration: configuration, style: .present)
        }
        #expect(error?.code == .invalidConfiguration)
    }

    @Test func launchWithComponentCardInvalidBrands() throws {
        let fixture = makeFixture()
        var configuration = PaymentSheet.Configuration()
        configuration.elementType = .component
        configuration.paymentMethodName = PaymentMethodKeys.card
        configuration.supportedCardBrands = [CardBrand(rawValue: "invalid_brand")]

        let error = #expect(throws: AirwallexError.self) {
            try present(session: fixture.session, host: fixture.host, configuration: configuration, style: .present)
        }
        #expect(error?.code == .invalidConfiguration)
    }

    @Test func launchWithComponentNilNameFallsBackToPaymentSheet() throws {
        let fixture = makeFixture()
        var configuration = PaymentSheet.Configuration()
        configuration.elementType = .component
        configuration.paymentMethodName = nil
        try present(session: fixture.session, host: fixture.host, configuration: configuration, style: .present)
    }

    @Test func launchWithPushStyleWithoutNavController() throws {
        let fixture = makeFixture()
        let error = #expect(throws: AirwallexError.self) {
            try present(session: fixture.session, host: fixture.host, configuration: PaymentSheet.Configuration(), style: .push)
        }
        #expect(error?.code == .invalidViewHierarchy)
    }

    @Test func launchWithComponentNonCardMethod() throws {
        let fixture = makeFixture()
        var configuration = PaymentSheet.Configuration()
        configuration.elementType = .component
        configuration.paymentMethodName = PaymentMethodKeys.applePay
        try present(session: fixture.session, host: fixture.host, configuration: configuration, style: .present)
    }

    @Test func secondPresentWhileOnScreenThrows() throws {
        let fixture = makeFixture()
        let sheet = try PaymentSheet(
            context: PaymentContext(session: fixture.session, hostViewController: fixture.host),
            configuration: PaymentSheet.Configuration()
        ) { _, _ in }
        try sheet.launch(style: .present)
        let error = #expect(throws: AirwallexError.self) {
            try sheet.launch(style: .present)
        }
        #expect(error?.code == .alreadyPresented)
    }

    @Test func configurationDefaultAppearanceHasDefaultTintColor() {
        let configuration = PaymentSheet.Configuration()
        let lightTraitCollection = UITraitCollection(userInterfaceStyle: .light)
        let darkTraitCollection = UITraitCollection(userInterfaceStyle: .dark)
        #expect(
            configuration.appearance.tintColor.resolvedColor(with: lightTraitCollection)
                == UIColor.awxColor(.theme).resolvedColor(with: lightTraitCollection)
        )
        #expect(
            configuration.appearance.tintColor.resolvedColor(with: darkTraitCollection)
                == UIColor.awxColor(.theme).resolvedColor(with: darkTraitCollection)
        )
    }

    @Test func configurationCanSetCustomTintColor() {
        var configuration = PaymentSheet.Configuration()
        configuration.appearance.tintColor = .systemRed
        #expect(configuration.appearance.tintColor == .systemRed)
    }

    @Test func launchWithConfigurationAppliesTintColorToPalette() throws {
        defer { Palette.tintColor = nil }
        let fixture = makeFixture()
        let customColor = UIColor.systemGreen
        var configuration = PaymentSheet.Configuration()
        configuration.appearance.tintColor = customColor
        try present(session: fixture.session, host: fixture.host, configuration: configuration, style: .present)
        #expect(Palette.tintColor == customColor)
    }

    private func present(
        session: Session,
        host: MockPaymentResultDelegate,
        configuration: PaymentSheet.Configuration,
        style: PaymentSheet.LaunchStyle
    ) throws(AirwallexError) {
        let sheet = try PaymentSheet(
            context: PaymentContext(session: session, hostViewController: host),
            configuration: configuration
        ) { [weak host] _, result in
            host?.record(result)
        }
        try sheet.launch(style: style)
    }

    private func configuration(
        elementType: PaymentSheet.ElementType = .paymentSheet,
        paymentMethods: [String]? = nil,
        supportedCardBrands: [CardBrand] = CardBrand.allAvailable
    ) -> PaymentSheet.Configuration {
        var configuration = PaymentSheet.Configuration()
        configuration.elementType = elementType
        configuration.paymentMethods = paymentMethods
        configuration.supportedCardBrands = supportedCardBrands
        return configuration
    }

    private func makeFixture() -> (intent: PaymentIntent, session: Session, host: MockPaymentResultDelegate) {
        let intent = PaymentIntent(
            id: "intent_id",
            status: .requiresPaymentMethod,
            amount: 1,
            currency: "AUD",
            customerId: "customer_id",
            clientSecret: "client_secret"
        )
        let session = Session(paymentIntent: intent, countryCode: "AU")
        return (intent, session, MockPaymentResultDelegate())
    }
}
