//
//  CheckoutSessionUITests.swift
//  AirwallexPaymentSheetTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCore
@testable import AirwallexPayment
@testable import AirwallexPaymentSheet
import PassKit
import Testing
import UIKit

@MainActor
@Suite
struct CheckoutSessionUITests {
    private let host = MockPaymentResultDelegate()

    @Test func checkoutLaunchRejectsEmptyToken() {
        let sheet = PaymentSheet(checkoutToken: "") { _, _ in }
        let error = #expect(throws: AirwallexError.self) {
            try sheet.launch(from: host)
        }
        #expect(error?.code == .invalidCheckoutSession)
        #expect(error?.message == "Checkout token required")
    }

    @Test func checkoutInitializerAcceptsUnloadedToken() {
        let sheet = PaymentSheet(checkoutToken: "checkout-token") { _, _ in }
        #expect(sheet.configuration.elementType == .paymentSheet)
        #expect(sheet.context.session.isCheckoutSession)
        #expect(sheet.context.session.checkoutToken == "checkout-token")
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
                    transactionMode: .oneOff,
                    resources: .init()
                ),
                PaymentMethodTypeConfig(
                    name: "card",
                    displayName: "Card",
                    transactionMode: .oneOff,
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
        checkoutConfiguration.applePayOptions = options
        checkoutConfiguration.appearance.tintColor = .systemRed
        checkoutConfiguration.autoSaveCardForFuturePayments = false
        checkoutConfiguration.hidePaymentConsents = true
        checkoutConfiguration.applePayButton.showsAsPrimaryButton = false
        checkoutConfiguration.checkoutButton.title = "Pay now"

        let sheet = try await loadSheet(
            response: response,
            configuration: checkoutConfiguration
        )

        #expect(sheet.configuration.elementType == .paymentSheet)
        #expect(sheet.configuration.layout == .tab)
        #expect(sheet.configuration.appearance.tintColor == .systemRed)
        #expect(sheet.configuration.applePayButton.showsAsPrimaryButton == false)
        #expect(sheet.configuration.checkoutButton.title == "Pay now")
        #expect(sheet.configuration.autoSaveCardForFuturePayments == false)
        #expect(sheet.configuration.hidePaymentConsents == true)
        #expect(sheet.configuration.supportedCardBrands == [.mastercard, .maestro])
        #expect(sheet.configuration.paymentMethods == ["ideal", "card"])
        #expect(sheet.configuration.requiredBillingContactFields == [.name, .phone, .address, .countryCode])
        #expect(sheet.context.session.applePayOptions?.supportedNetworks == [PKPaymentNetwork.visa])
    }

    @Test func checkoutButtonAndApplePayDeriveSubmitTypeFromUIOptions() async throws {
        let response = makeResponse(uiOptions: .init(submitType: .book))
        let sheet = try await loadSheet(response: response)
        #expect(sheet.configuration.checkoutButton.submitType == .book)
        #expect(sheet.configuration.applePayButton.buttonType == .book)
    }

    @Test func checkoutButtonSubmitTypeFallsBackToMode() async throws {
        let subscribe = PaymentSheet.CheckoutConfiguration().makeSheetConfiguration(
            from: makeResponse(mode: .subscription)
        )
        #expect(subscribe.checkoutButton.submitType == .subscribe)
        #expect(subscribe.applePayButton.buttonType == .subscribe)

        let setup = try await loadSheet(response: makeResponse(mode: .setup))
        #expect(setup.configuration.checkoutButton.submitType == .save)
        #expect(setup.configuration.applePayButton.buttonType == .setUp)

        let payment = try await loadSheet(response: makeResponse())
        #expect(payment.configuration.checkoutButton.submitType == nil)
        #expect(payment.configuration.applePayButton.buttonType == nil)
    }

    @Test func merchantCheckoutButtonAndApplePaySettingsWinOverResponse() async throws {
        var checkoutConfiguration = PaymentSheet.CheckoutConfiguration()
        checkoutConfiguration.checkoutButton.title = "Pay now"
        checkoutConfiguration.applePayButton.buttonType = .donate
        let response = makeResponse(uiOptions: .init(submitType: .save))

        let sheet = try await loadSheet(response: response, configuration: checkoutConfiguration)
        #expect(sheet.configuration.checkoutButton.title == "Pay now")
        #expect(sheet.configuration.checkoutButton.submitType == .save)
        #expect(sheet.configuration.applePayButton.buttonType == .donate)
    }

    @Test func submitTypeIgnoredWhenTitleIsSet() async throws {
        var configuration = PaymentSheet.Configuration()
        configuration.checkoutButton.title = "Pay now"
        configuration.checkoutButton.submitType = .book
        let context = PaymentSheetUIContext()
        context.apply(configuration)

        let provider = PaymentSheetMethodProvider(context: PaymentContext(session: TestSessionFactory.session()))
        let controller = NewCardPaymentSectionController(
            cardPaymentMethod: PaymentMethodTypeConfig(
                name: "card",
                displayName: "Card",
                transactionMode: .oneOff,
                cardSchemes: CardBrand.allAvailable,
                resources: .init()
            ),
            methodProvider: provider,
            uiContext: context,
            switchToConsentPaymentAction: {}
        )
        #expect(controller.makeCheckoutButtonViewModel(checkoutAction: {}).title == "Pay now")
    }

    @Test func submitTypeDrivesCheckoutButtonTitle() {
        var configuration = PaymentSheet.Configuration()
        configuration.checkoutButton.submitType = .book
        let context = PaymentSheetUIContext()
        context.apply(configuration)

        let provider = PaymentSheetMethodProvider(context: PaymentContext(session: TestSessionFactory.session()))
        let controller = NewCardPaymentSectionController(
            cardPaymentMethod: PaymentMethodTypeConfig(
                name: "card",
                displayName: "Card",
                transactionMode: .oneOff,
                cardSchemes: CardBrand.allAvailable,
                resources: .init()
            ),
            methodProvider: provider,
            uiContext: context,
            switchToConsentPaymentAction: {}
        )
        #expect(controller.makeCheckoutButtonViewModel(checkoutAction: {}).title == "Book")
    }

    @Test func checkoutLayoutComesFromUIOptions() async throws {
        let response = makeResponse(
            uiOptions: .init(layout: .init(type: .accordion))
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
                    transactionMode: .oneOff,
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
                    transactionMode: .oneOff,
                    cardSchemes: [.visa],
                    resources: .init()
                )
            ],
            dataCollection: CheckoutSessionResponse.DataCollection(name: true, email: true)
        )
        let sheet = try await loadSheet(response: response, configuration: checkoutConfiguration)
        let context = sheet.context
        let provider = PaymentSheetMethodProvider(
            context: context,
            hidePaymentConsents: sheet.configuration.hidePaymentConsents
        )

        let paymentVC = PaymentViewController(
            methodProvider: provider,
            configuration: sheet.configuration
        ) { _, _ in }
        #expect(paymentVC.uiContext.layout == .tab)
        #expect(paymentVC.uiContext.requiredBillingContactFields == [.name, .email])
        #expect(paymentVC.uiContext.autoSaveCardForFuturePayments == false)
        #expect(paymentVC.uiContext.applePayButtonConfiguration.showsAsPrimaryButton == true)
        #expect(Palette.tintColor == .systemGreen)

        Palette.tintColor = nil
        let mock = MockAPIClient()
        mock.checkoutSessionRequest.handler = { _ in response }
        let element = try await PaymentElement(
            session: Session(checkoutToken: "checkout-token"),
            configuration: checkoutConfiguration.makeShellConfiguration(),
            delegate: host,
            apiClient: mock
        )
        #expect(element.uiContext.layout == .tab)
        #expect(element.uiContext.requiredBillingContactFields == [.name, .email])
        #expect(element.uiContext.autoSaveCardForFuturePayments == false)
        #expect(Palette.tintColor == .systemGreen)
    }

    @Test func elementAppliesCheckoutConfigurationOnceOnInitialLoad() async throws {
        defer { Palette.tintColor = nil }
        var checkoutConfiguration = PaymentSheet.CheckoutConfiguration()
        checkoutConfiguration.appearance.tintColor = .systemBlue
        let initialResponse = makeResponse(
            methods: [
                PaymentMethodTypeConfig(
                    name: "card",
                    displayName: "Card",
                    transactionMode: .oneOff,
                    cardSchemes: [.visa],
                    resources: .init()
                )
            ],
            dataCollection: CheckoutSessionResponse.DataCollection(name: true)
        )
        let refreshedResponse = makeResponse(
            methods: [
                PaymentMethodTypeConfig(
                    name: "card",
                    displayName: "Card",
                    transactionMode: .oneOff,
                    cardSchemes: [.mastercard],
                    resources: .init()
                )
            ],
            dataCollection: CheckoutSessionResponse.DataCollection(name: true, email: true, phoneNumber: true),
            uiOptions: .init(layout: .init(type: .accordion))
        )
        let mock = MockAPIClient()
        mock.checkoutSessionRequest.handler = { _ in initialResponse }
        mock.checkoutSessionRetrieve.handler = { _ in refreshedResponse }

        let session = Session(checkoutToken: "checkout-token")
        let element = try await PaymentElement(
            session: session,
            configuration: checkoutConfiguration.makeShellConfiguration(),
            delegate: host,
            apiClient: mock
        )
        #expect(element.uiContext.layout == .tab)
        #expect(element.uiContext.requiredBillingContactFields == [.name])
        #expect(element.configuration.supportedCardBrands == [.visa])
        #expect(mock.checkoutSessionRequest.requests.count == 1)
        #expect(mock.checkoutSessionRetrieve.requests.isEmpty)

        let provider = try #require(element.methodProvider as? PaymentSheetMethodProvider)
        try await provider.getPaymentMethodTypes()

        #expect(mock.checkoutSessionRequest.requests.count == 1)
        #expect(mock.checkoutSessionRetrieve.requests.count == 1)
        #expect(element.uiContext.layout == .tab)
        #expect(element.uiContext.requiredBillingContactFields == [.name])
        #expect(element.configuration.supportedCardBrands == [.visa])
    }

    @Test func sheetAndElementUpdateLanguageFromCheckoutLocale() async throws {
        let response = makeResponse(
            methods: [
                PaymentMethodTypeConfig(
                    name: "card",
                    displayName: "Card",
                    transactionMode: .oneOff,
                    cardSchemes: [.visa],
                    resources: .init()
                )
            ],
            locale: "fr"
        )

        // PaymentSheet: PaymentViewController is created before checkout loads
        let sheetMock = MockAPIClient()
        sheetMock.checkoutSessionRequest.handler = { _ in response }
        sheetMock.checkoutSessionRetrieve.handler = { _ in response }
        let sheet = PaymentSheet(checkoutToken: "checkout-token") { _, _ in }
        let sheetContext = PaymentContext(
            session: sheet.context.session,
            hostViewController: host,
            apiClient: sheetMock
        )
        let sheetProvider = try #require(
            PaymentSheet.makeMethodProvider(
                context: sheetContext,
                configuration: sheet.configuration
            ) as? PaymentSheetMethodProvider
        )
        let paymentVC = PaymentViewController(
            methodProvider: sheetProvider,
            configuration: sheet.configuration
        ) { _, _ in }
        sheet.observeCheckoutSession(on: sheetProvider)
        paymentVC.loadViewIfNeeded()
        try await sheetProvider.getPaymentMethodTypes()
        #expect(paymentVC.uiContext.language == .french)

        // PaymentElement: UIContext is created before checkout loads
        let elementMock = MockAPIClient()
        elementMock.checkoutSessionRequest.handler = { _ in response }
        let element = try await PaymentElement(
            session: Session(checkoutToken: "checkout-token"),
            delegate: host,
            apiClient: elementMock
        )
        #expect(element.uiContext.language == .french)
    }

    @Test func paymentViewControllerAppliesCheckoutConfigurationAfterSheetDeallocates() async throws {
        let response = makeResponse(
            methods: [
                PaymentMethodTypeConfig(
                    name: "card",
                    displayName: "Card",
                    transactionMode: .oneOff,
                    cardSchemes: [.visa],
                    resources: .init()
                ),
                PaymentMethodTypeConfig(
                    name: "ideal",
                    displayName: "iDEAL",
                    transactionMode: .oneOff,
                    resources: .init(hasSchema: true)
                )
            ],
            dataCollection: CheckoutSessionResponse.DataCollection(name: true, email: true),
            uiOptions: .init(layout: .init(type: .accordion)),
            locale: "fr"
        )
        let mock = MockAPIClient()
        mock.checkoutSessionRequest.handler = { _ in response }
        mock.checkoutSessionRetrieve.handler = { _ in response }

        let paymentVC: PaymentViewController
        let provider: PaymentMethodProvider
        do {
            let sheet = PaymentSheet(checkoutToken: "checkout-token") { _, _ in }
            let context = PaymentContext(
                session: sheet.context.session,
                hostViewController: host,
                apiClient: mock
            )
            provider = try PaymentSheet.makeMethodProvider(
                context: context,
                configuration: sheet.configuration
            )
            paymentVC = PaymentViewController(
                methodProvider: provider,
                configuration: sheet.configuration
            ) { _, _ in }
            sheet.observeCheckoutSession(on: provider)
        }

        paymentVC.loadViewIfNeeded()
        try await provider.getPaymentMethodTypes()

        #expect(paymentVC.layout == .accordion)
        #expect(paymentVC.uiContext.layout == .accordion)
        #expect(paymentVC.uiContext.requiredBillingContactFields == [.name, .email])
        #expect(paymentVC.uiContext.language == .french)
    }

    @Test func checkoutElementRejectsEmptyToken() async {
        let error = await #expect(throws: AirwallexError.self) {
            try await PaymentElement(checkoutToken: "", delegate: host)
        }
        #expect(error?.code == .invalidCheckoutSession)
        #expect(error?.message == "Checkout token required")
    }

    @Test func checkoutElementFailsWhenMethodsAreNotConverted() async {
        let mock = MockAPIClient()
        mock.checkoutSessionRequest.handler = { _ in
            makeResponse(
                methods: [
                    PaymentMethodTypeConfig(
                        name: "card",
                        displayName: "Card",
                        transactionMode: .oneOff,
                        resources: .init()
                    )
                ]
            )
        }
        let error = await #expect(throws: AirwallexError.self) {
            try await PaymentElement(
                session: Session(checkoutToken: "checkout-token"),
                delegate: host,
                apiClient: mock
            )
        }
        #expect(error?.code == .noPaymentMethodsAvailable)
        #expect(error?.localizedDescription == "No payment methods available for this transaction.")
    }

    private func loadSheet(
        response: CheckoutSessionResponse,
        configuration: PaymentSheet.CheckoutConfiguration = PaymentSheet.CheckoutConfiguration()
    ) async throws -> PaymentSheet {
        let sheet = PaymentSheet(checkoutToken: "checkout-token", configuration: configuration) { _, _ in }
        let apiClient = MockAPIClient()
        apiClient.checkoutSessionRequest.handler = { _ in response }
        let context = PaymentContext(
            session: sheet.context.session,
            hostViewController: host,
            apiClient: apiClient
        )
        let provider = try #require(
            PaymentSheet.makeMethodProvider(context: context, configuration: sheet.configuration) as? PaymentSheetMethodProvider
        )
        sheet.observeCheckoutSession(on: provider)
        do {
            try await provider.getPaymentMethodTypes()
        } catch where error.code == .noPaymentMethodsAvailable {
            #expect(error.localizedDescription == "No payment methods available for this transaction.")
        }
        return sheet
    }

    private func makeResponse(
        mode: CheckoutSessionResponse.Mode = .payment,
        networks: [CardBrand]? = nil,
        methods: [PaymentMethodTypeConfig]? = nil,
        saveMode: CheckoutSessionResponse.PaymentMethodSave.Mode? = nil,
        dataCollection: CheckoutSessionResponse.DataCollection = CheckoutSessionResponse.DataCollection(),
        uiOptions: CheckoutSessionResponse.UIOptions? = nil,
        locale: String? = nil
    ) -> CheckoutSessionResponse {
        CheckoutSessionResponse(
            sellerId: "seller",
            mode: mode,
            status: .requested,
            expiresAt: "2026-10-26T00:00:00Z",
            configuration: .init(
                paymentOptions: .init(
                    supportedCardNetworks: networks,
                    paymentMethodSave: saveMode.map { CheckoutSessionResponse.PaymentMethodSave(mode: $0) }
                )
            ),
            dataCollection: dataCollection,
            locale: locale,
            currency: "AUD",
            ipCountryCode: "AU",
            clientSecret: "secret",
            customerId: "cus_1",
            uiOptions: uiOptions,
            availablePaymentMethods: methods
        )
    }
}
