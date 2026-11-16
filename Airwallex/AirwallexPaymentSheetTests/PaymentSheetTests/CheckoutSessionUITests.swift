//
//  CheckoutSessionUITests.swift
//  AirwallexPaymentSheetTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexCoreSwift
@testable import AirwallexPayment
@testable import AirwallexPaymentSheet
import PassKit
import Testing
import UIKit

@MainActor
@Suite
struct CheckoutSessionUITests {
    private let host = MockPaymentResultDelegate()

    @Test func intentInitializerRejectsCheckoutSession() {
        let context = makeContext(response: makeResponse())
        let error = #expect(throws: PaymentSheet.LaunchError.self) {
            try PaymentSheet(context: context, configuration: PaymentSheet.Configuration()) { _, _ in }
        }
        #expect(checkoutMessage(error) == "Checkout session must use the checkout initializer")
    }

    @Test func checkoutInitializerRejectsIntentSession() {
        let intent = PaymentIntent(
            id: "int_1",
            status: .requiresPaymentMethod,
            amount: 1,
            currency: "AUD",
            clientSecret: "secret"
        )
        let session = Session(paymentIntent: intent, countryCode: "AU")
        let context = PaymentContext(session: session, hostViewController: host, apiClient: nil)
        let error = #expect(throws: PaymentSheet.LaunchError.self) {
            try PaymentSheet(checkoutContext: context) { _, _ in }
        }
        #expect(checkoutMessage(error) == "Checkout token required")
    }

    @Test func checkoutInitializerAcceptsUnloadedSession() throws {
        let session = Session(checkoutToken: "checkout-token")
        let context = PaymentContext(session: session, hostViewController: host, apiClient: nil)
        let sheet = try PaymentSheet(checkoutContext: context) { _, _ in }
        #expect(sheet.configuration.elementType == .paymentSheet)
    }

    @Test func checkoutInitializerMergesResponseIntoSheetConfiguration() async throws {
        var options = ApplePayOptions(merchantIdentifier: "merchant.id")
        options.supportedNetworks = [.visa]
        let response = makeResponse(
            networks: [.mastercard, CardBrand(rawValue: "nope"), CardBrand(rawValue: "MASTERCARD")],
            methods: [
                PaymentMethodTypeConfig(
                    name: "ideal",
                    displayName: "iDEAL",
                    transactionMode: TransactionMode.oneOff,
                    resources: .init()
                ),
                PaymentMethodTypeConfig(
                    name: "card",
                    displayName: "Card",
                    transactionMode: TransactionMode.oneOff,
                    cardSchemes: [.visa],
                    resources: .init()
                )
            ],
            saveMode: .disabled,
            dataCollection: CheckoutSessionResponse.DataCollection(
                billingAddress: true,
                name: true,
                email: false,
                phoneNumber: true,
                taxId: true
            )
        )
        var checkoutConfiguration = PaymentSheet.CheckoutConfiguration()
        checkoutConfiguration.appearance.tintColor = .systemRed
        checkoutConfiguration.autoSaveCardForFuturePayments = false
        checkoutConfiguration.hidePaymentConsents = true
        checkoutConfiguration.applePayButton.showsAsPrimaryButton = false
        checkoutConfiguration.checkoutButton.title = "Pay now"

        let sheet = try await loadSheet(
            response: response,
            configuration: checkoutConfiguration,
            applePayOptions: options
        )

        #expect(sheet.configuration.elementType == .paymentSheet)
        #expect(sheet.configuration.layout == .tab)
        #expect(sheet.configuration.appearance.tintColor == .systemRed)
        #expect(sheet.configuration.applePayButton.showsAsPrimaryButton == false)
        #expect(sheet.configuration.checkoutButton.title == "Pay now")
        #expect(sheet.configuration.autoSaveCardForFuturePayments == false)
        #expect(sheet.configuration.hidePaymentConsents == true)
        #expect(sheet.configuration.supportedCardBrands == [.mastercard])
        #expect(sheet.configuration.paymentMethods == ["ideal", "card"])
        #expect(sheet.configuration.requiredBillingContactFields == [.name, .phone, .address, .countryCode])
        #expect(sheet.context.session.applePayOptions?.supportedNetworks == [PKPaymentNetwork.visa])
    }

    @Test func checkoutLayoutComesFromUIOptions() async throws {
        let response = makeResponse(
            uiOptions: .init(layout: .init(paymentMethods: .accordion))
        )
        let sheet = try await loadSheet(response: response)
        #expect(sheet.configuration.layout == .accordion)
    }

    @Test func supportedCardBrandsFallsBackToCardMethodSchemes() async throws {
        let response = makeResponse(
            networks: [],
            methods: [
                PaymentMethodTypeConfig(
                    name: "card",
                    displayName: "Card",
                    transactionMode: TransactionMode.oneOff,
                    cardSchemes: [.visa, .amex],
                    resources: .init()
                )
            ]
        )
        let sheet = try await loadSheet(response: response)
        #expect(sheet.configuration.supportedCardBrands == [.visa, .amex])
    }

    @Test func supportedCardBrandsStayEmptyWhenResponseHasNone() async throws {
        let sheet = try await loadSheet(response: makeResponse())
        #expect(sheet.configuration.supportedCardBrands == [])
    }

    @Test func sheetAndElementApplyMergedConfiguration() async throws {
        defer { Palette.tintColor = nil }
        var checkoutConfiguration = PaymentSheet.CheckoutConfiguration()
        checkoutConfiguration.appearance.tintColor = .systemGreen
        checkoutConfiguration.autoSaveCardForFuturePayments = false
        let response = makeResponse(
            methods: [
                PaymentMethodTypeConfig(
                    name: "card",
                    displayName: "Card",
                    transactionMode: TransactionMode.oneOff,
                    cardSchemes: [.visa],
                    resources: .init()
                )
            ],
            dataCollection: CheckoutSessionResponse.DataCollection(name: true, email: true)
        )
        let sheet = try await loadSheet(response: response, configuration: checkoutConfiguration)
        let context = sheet.context
        let provider = CheckoutSessionMethodProvider(
            context: context,
            hidePaymentConsents: sheet.configuration.hidePaymentConsents
        )

        let paymentVC = PaymentViewController(
            methodProvider: provider,
            configuration: sheet.configuration
        ) { _, _ in }
        #expect(paymentVC.paymentUIContext.layout == .tab)
        #expect(paymentVC.paymentUIContext.requiredBillingContactFields == [.name, .email])
        #expect(paymentVC.paymentUIContext.autoSaveCardForFuturePayments == false)
        #expect(paymentVC.paymentUIContext.applePayButtonConfiguration.showsAsPrimaryButton == true)
        #expect(Palette.tintColor == .systemGreen)

        Palette.tintColor = nil
        let element = try await PaymentElement(
            checkoutContext: context,
            configuration: checkoutConfiguration,
            delegate: host
        )
        #expect(element.paymentUIContext.layout == .tab)
        #expect(element.paymentUIContext.requiredBillingContactFields == [.name, .email])
        #expect(element.paymentUIContext.autoSaveCardForFuturePayments == false)
        #expect(Palette.tintColor == .systemGreen)
    }

    @Test func intentElementRejectsCheckoutSession() async {
        let context = makeContext(response: makeResponse())
        let error = await #expect(throws: PaymentSheet.LaunchError.self) {
            try await PaymentElement(context: context, delegate: host)
        }
        #expect(checkoutMessage(error) == "Checkout session must use the checkout initializer")
    }

    @Test func checkoutElementRejectsIntentSession() async {
        let intent = PaymentIntent(
            id: "int_1",
            status: .requiresPaymentMethod,
            amount: 1,
            currency: "AUD",
            clientSecret: "secret"
        )
        let session = Session(paymentIntent: intent, countryCode: "AU")
        let context = PaymentContext(session: session, hostViewController: host, apiClient: nil)
        let error = await #expect(throws: PaymentSheet.LaunchError.self) {
            try await PaymentElement(checkoutContext: context, delegate: host)
        }
        #expect(checkoutMessage(error) == "Checkout token required")
    }

    @Test func checkoutElementFailsWhenMethodsAreNotConverted() async {
        let context = makeContext(response: makeResponse(
            methods: [
                PaymentMethodTypeConfig(
                    name: "card",
                    displayName: "Card",
                    transactionMode: TransactionMode.oneOff,
                    resources: .init()
                )
            ]
        ))
        let error = await #expect(throws: PaymentSheet.LaunchError.self) {
            try await PaymentElement(checkoutContext: context, delegate: host)
        }
        guard let error, case .invalidSession(let underlying) = error else { return }
        #expect(underlying.localizedDescription == "No payment methods available for this transaction.")
    }

    private func loadSheet(
        response: CheckoutSessionResponse,
        configuration: PaymentSheet.CheckoutConfiguration = PaymentSheet.CheckoutConfiguration(),
        applePayOptions: ApplePayOptions? = nil
    ) async throws -> PaymentSheet {
        let context = makeContext(response: response, applePayOptions: applePayOptions)
        let sheet = try PaymentSheet(checkoutContext: context, configuration: configuration) { _, _ in }
        let provider = try #require(
            PaymentSheet.makeMethodProvider(context: context, configuration: sheet.configuration) as? CheckoutSessionMethodProvider
        )
        sheet.installCheckoutLoadHandler(on: provider)
        do {
            try await provider.getPaymentMethodTypes()
        } catch let error as ErrorMessage {
            #expect(error.localizedDescription == "No payment methods available for this transaction.")
        }
        return sheet
    }

    private func makeContext(
        response: CheckoutSessionResponse,
        applePayOptions: ApplePayOptions? = nil
    ) -> PaymentContext {
        let session = Session(checkoutToken: "checkout-token", applePayOptions: applePayOptions)
        session.apply(response)
        return PaymentContext(session: session, hostViewController: host, apiClient: MockAPIClient())
    }

    private func makeResponse(
        networks: [CardBrand]? = nil,
        methods: [PaymentMethodTypeConfig]? = nil,
        saveMode: CheckoutSessionResponse.PaymentMethodSave.Mode? = nil,
        dataCollection: CheckoutSessionResponse.DataCollection = CheckoutSessionResponse.DataCollection(),
        uiOptions: CheckoutSessionResponse.UIOptions? = nil
    ) -> CheckoutSessionResponse {
        CheckoutSessionResponse(
            sellerId: "seller",
            uiMode: "HOSTED",
            mode: .payment,
            status: .requested,
            expiresAt: "2026-10-26T00:00:00Z",
            configuration: .init(
                paymentOptions: .init(
                    supportedCardNetworks: networks,
                    paymentMethodSave: saveMode.map { CheckoutSessionResponse.PaymentMethodSave(mode: $0) }
                )
            ),
            dataCollection: dataCollection,
            currency: "AUD",
            ipCountryCode: "AU",
            clientSecret: "secret",
            customerId: "cus_1",
            uiOptions: uiOptions,
            availablePaymentMethods: methods
        )
    }

    private func checkoutMessage(_ error: PaymentSheet.LaunchError?) -> String? {
        guard let error, case .invalidSession(let underlying) = error,
              let validation = underlying as? Session.ValidationError,
              case .invalidCheckoutSession(let message) = validation else {
            return nil
        }
        return message
    }
}
