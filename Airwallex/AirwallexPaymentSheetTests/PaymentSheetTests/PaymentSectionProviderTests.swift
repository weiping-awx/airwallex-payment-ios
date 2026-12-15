//
//  PaymentSectionProviderTests.swift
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
struct PaymentSectionProviderTests {

    private let applePayMethod = PaymentMethodTypeConfig(
        name: PaymentMethodKeys.applePay,
        displayName: "Apple Pay",
        transactionMode: .oneOff,
        resources: .init(hasSchema: false)
    )

    private let cardMethod = PaymentMethodTypeConfig(
        name: PaymentMethodKeys.card,
        displayName: "Card",
        transactionMode: .oneOff,
        cardSchemes: [.visa],
        resources: .init(hasSchema: false)
    )

    private let alipayMethod = PaymentMethodTypeConfig(
        name: "alipayhk",
        displayName: "AlipayHK",
        transactionMode: .oneOff,
        resources: .init(hasSchema: true)
    )

    // MARK: - makeMethodProvider

    @Test(arguments: [true, false])
    func makeMethodProviderForwardsShowsAsPrimaryButton(showsAsPrimaryButton: Bool) throws {
        let context = PaymentContext(session: TestSessionFactory.session())
        var configuration = PaymentSheet.Configuration()
        configuration.applePayButton.showsAsPrimaryButton = showsAsPrimaryButton

        let provider = try #require(
            PaymentSheet.makeMethodProvider(context: context, configuration: configuration) as? PaymentSheetMethodProvider
        )
        #expect(provider.isApplePayShownAsPrimaryButton == showsAsPrimaryButton)
    }

    @Test func makeMethodProviderForCheckoutSessionForwardsShowsAsPrimaryButton() throws {
        var checkoutConfiguration = PaymentSheet.CheckoutConfiguration()
        checkoutConfiguration.applePayButton.showsAsPrimaryButton = false
        let sheet = try PaymentSheet(
            checkoutToken: "checkout-token",
            configuration: checkoutConfiguration
        ) { _, _ in }

        let provider = try #require(
            PaymentSheet.makeMethodProvider(context: sheet.context, configuration: sheet.configuration) as? PaymentSheetMethodProvider
        )
        #expect(provider.isApplePayShownAsPrimaryButton == false)
    }

    // MARK: - PaymentMethodProvider Split

    @Test func methodProviderSplitWhenApplePayIsPrimary() {
        let provider = MockMethodProvider(
            methods: [applePayMethod, cardMethod, alipayMethod],
            consents: [],
            isApplePayShownAsPrimaryButton: true
        )
        provider.selectedMethod = cardMethod

        #expect(provider.methods.map(\.name) == [PaymentMethodKeys.applePay, PaymentMethodKeys.card, "alipayhk"])
        #expect(provider.primaryApplePayMethod?.name == PaymentMethodKeys.applePay)
        #expect(provider.selectableMethods.map(\.name) == [PaymentMethodKeys.card, "alipayhk"])
        #expect(provider.methodsForAccordionPosition(.top).isEmpty)
        #expect(provider.methodsForAccordionPosition(.bottom).map(\.name) == ["alipayhk"])
    }

    @Test func methodProviderSplitWhenApplePayIsInline() {
        let provider = MockMethodProvider(
            methods: [applePayMethod, cardMethod, alipayMethod],
            consents: [],
            isApplePayShownAsPrimaryButton: false
        )
        provider.selectedMethod = cardMethod

        #expect(provider.methods.map(\.name) == [PaymentMethodKeys.applePay, PaymentMethodKeys.card, "alipayhk"])
        #expect(provider.primaryApplePayMethod == nil)
        #expect(provider.selectableMethods.map(\.name) == [PaymentMethodKeys.applePay, PaymentMethodKeys.card, "alipayhk"])
        #expect(provider.methodsForAccordionPosition(.top).map(\.name) == [PaymentMethodKeys.applePay])
        #expect(provider.methodsForAccordionPosition(.bottom).map(\.name) == ["alipayhk"])
    }

    // MARK: - PaymentViewController Tab Layout

    @Test func paymentViewControllerTabLayoutPinsApplePayWhenShowsAsPrimaryButtonIsTrue() {
        let provider = MockMethodProvider(
            methods: [applePayMethod, cardMethod],
            consents: [],
            isApplePayShownAsPrimaryButton: true
        )
        provider.selectedMethod = cardMethod
        var configuration = PaymentSheet.Configuration()
        configuration.layout = .tab
        configuration.applePayButton.showsAsPrimaryButton = true

        let paymentVC = PaymentViewController(
            methodProvider: provider,
            configuration: configuration
        ) { _, _ in }

        #expect(paymentVC.sections() == [.listTitle, .applePay, .methodList, .cardPaymentNew])
    }

    @Test func paymentViewControllerTabLayoutShowsApplePayInlineWhenShowsAsPrimaryButtonIsFalse() {
        let provider = MockMethodProvider(
            methods: [applePayMethod, cardMethod],
            consents: [],
            isApplePayShownAsPrimaryButton: false
        )
        provider.selectedMethod = applePayMethod
        var configuration = PaymentSheet.Configuration()
        configuration.layout = .tab
        configuration.applePayButton.showsAsPrimaryButton = false

        let paymentVC = PaymentViewController(
            methodProvider: provider,
            configuration: configuration
        ) { _, _ in }

        #expect(paymentVC.sections() == [.listTitle, .methodList, .applePay])

        provider.selectedMethod = cardMethod
        #expect(paymentVC.sections() == [.listTitle, .methodList, .cardPaymentNew])
    }

    @Test func paymentViewControllerTabLayoutSingleApplePayRespectsShowsAsPrimaryButton() {
        let primaryProvider = MockMethodProvider(
            methods: [applePayMethod],
            consents: [],
            isApplePayShownAsPrimaryButton: true
        )
        primaryProvider.selectedMethod = nil

        var primaryConfig = PaymentSheet.Configuration()
        primaryConfig.layout = .tab
        primaryConfig.applePayButton.showsAsPrimaryButton = true
        let primaryVC = PaymentViewController(
            methodProvider: primaryProvider,
            configuration: primaryConfig
        ) { _, _ in }
        #expect(primaryVC.sections() == [.listTitle, .applePay])

        let inlineProvider = MockMethodProvider(
            methods: [applePayMethod],
            consents: [],
            isApplePayShownAsPrimaryButton: false
        )
        inlineProvider.selectedMethod = applePayMethod
        var inlineConfig = PaymentSheet.Configuration()
        inlineConfig.layout = .tab
        inlineConfig.applePayButton.showsAsPrimaryButton = false
        let inlineVC = PaymentViewController(
            methodProvider: inlineProvider,
            configuration: inlineConfig
        ) { _, _ in }
        #expect(inlineVC.sections() == [.listTitle, .methodList, .applePay])
    }

    // MARK: - PaymentViewController Accordion Layout

    @Test func paymentViewControllerAccordionWithApplePayAndCardFallsBackToTabOnlyWhenPrimary() {
        let primaryProvider = MockMethodProvider(
            methods: [applePayMethod, cardMethod],
            consents: [],
            isApplePayShownAsPrimaryButton: true
        )
        primaryProvider.selectedMethod = cardMethod

        var primaryConfig = PaymentSheet.Configuration()
        primaryConfig.layout = .accordion
        primaryConfig.applePayButton.showsAsPrimaryButton = true
        let primaryVC = PaymentViewController(
            methodProvider: primaryProvider,
            configuration: primaryConfig
        ) { _, _ in }
        #expect(primaryVC.sectionProvider.effectiveLayout == .tab)
        #expect(primaryVC.sections() == [.listTitle, .applePay, .methodList, .cardPaymentNew])

        let inlineProvider = MockMethodProvider(
            methods: [applePayMethod, cardMethod],
            consents: [],
            isApplePayShownAsPrimaryButton: false
        )
        inlineProvider.selectedMethod = cardMethod

        var inlineConfig = PaymentSheet.Configuration()
        inlineConfig.layout = .accordion
        inlineConfig.applePayButton.showsAsPrimaryButton = false
        let inlineVC = PaymentViewController(
            methodProvider: inlineProvider,
            configuration: inlineConfig
        ) { _, _ in }
        #expect(inlineVC.sectionProvider.effectiveLayout == .accordion)
        #expect(inlineVC.sections() == [.listTitle, .accordion(.top), .cardPaymentNew])

        inlineProvider.selectedMethod = applePayMethod
        #expect(inlineVC.sections() == [.listTitle, .applePay, .accordion(.bottom)])
    }

    @Test func paymentViewControllerAccordionWithThreeMethodsRespectsShowsAsPrimaryButton() {
        let primaryProvider = MockMethodProvider(
            methods: [applePayMethod, cardMethod, alipayMethod],
            consents: [],
            isApplePayShownAsPrimaryButton: true
        )
        primaryProvider.selectedMethod = cardMethod

        var primaryConfig = PaymentSheet.Configuration()
        primaryConfig.layout = .accordion
        primaryConfig.applePayButton.showsAsPrimaryButton = true
        let primaryVC = PaymentViewController(
            methodProvider: primaryProvider,
            configuration: primaryConfig
        ) { _, _ in }
        #expect(primaryVC.sections() == [.listTitle, .applePay, .cardPaymentNew, .accordion(.bottom)])

        let inlineProvider = MockMethodProvider(
            methods: [applePayMethod, cardMethod, alipayMethod],
            consents: [],
            isApplePayShownAsPrimaryButton: false
        )
        inlineProvider.selectedMethod = cardMethod

        var inlineConfig = PaymentSheet.Configuration()
        inlineConfig.layout = .accordion
        inlineConfig.applePayButton.showsAsPrimaryButton = false
        let inlineVC = PaymentViewController(
            methodProvider: inlineProvider,
            configuration: inlineConfig
        ) { _, _ in }
        #expect(inlineVC.sections() == [.listTitle, .accordion(.top), .cardPaymentNew, .accordion(.bottom)])

        inlineProvider.selectedMethod = applePayMethod
        #expect(inlineVC.sections() == [.listTitle, .applePay, .accordion(.bottom)])
    }

    // MARK: - SinglePaymentMethodProvider & addCard Edge Cases

    @Test func singlePaymentMethodProviderNeverShowsMethodTabWithShowsAsPrimaryButtonFalse() async throws {
        let context = PaymentContext(session: TestSessionFactory.session())
        let provider = SinglePaymentMethodProvider(context: context, name: PaymentMethodKeys.applePay)
        try await provider.getPaymentMethodTypes()

        var configuration = PaymentSheet.Configuration()
        configuration.elementType = .component(PaymentMethodKeys.applePay)
        configuration.applePayButton.showsAsPrimaryButton = false

        let paymentVC = PaymentViewController(
            methodProvider: provider,
            configuration: configuration
        ) { _, _ in }

        #expect(paymentVC.sections() == [.listTitle, .applePay])
        let controller = paymentVC.sectionController(for: .applePay)
        #expect(controller.items == ["applePayButton"])
    }

    @Test func addCardElementTypeOmitsCardSectionBeforeMethodsLoadAndShowsItAfter() {
        let provider = MockMethodProvider(methods: [], consents: [])
        var configuration = PaymentSheet.Configuration()
        configuration.elementType = .addCard

        let paymentVC = PaymentViewController(
            methodProvider: provider,
            configuration: configuration
        ) { _, _ in }

        #expect(paymentVC.sections() == [.listTitle])

        provider.methods = [cardMethod]
        provider.selectedMethod = cardMethod
        #expect(paymentVC.sections() == [.listTitle, .cardPaymentNew])
    }

    // MARK: - Checkout Session Preservation

    @Test func checkoutSessionMergePreservesShowsAsPrimaryButtonFalseInPaymentViewController() async throws {
        var applePayOptions = ApplePayOptions(merchantIdentifier: "merchant.id")
        applePayOptions.supportedNetworks = [.visa]

        var checkoutConfiguration = PaymentSheet.CheckoutConfiguration()
        checkoutConfiguration.applePayOptions = applePayOptions
        checkoutConfiguration.applePayButton.showsAsPrimaryButton = false

        let response = CheckoutSessionResponse(
            sellerId: "seller",
            mode: .payment,
            status: .requested,
            expiresAt: "2026-10-26T00:00:00Z",
            configuration: .init(paymentOptions: .init(supportedCardNetworks: [.visa])),
            dataCollection: .init(),
            locale: nil,
            currency: "AUD",
            ipCountryCode: "AU",
            clientSecret: "secret",
            customerId: "cus_1",
            uiOptions: .init(layout: .init(type: .accordion)),
            availablePaymentMethods: [applePayMethod, cardMethod]
        )

        let mock = MockAPIClient()
        mock.checkoutSessionRequest.handler = { _ in response }
        mock.checkoutSessionRetrieve.handler = { _ in response }

        let sheet = try PaymentSheet(
            checkoutToken: "checkout-token",
            configuration: checkoutConfiguration
        ) { _, _ in }
        let context = PaymentContext(
            session: sheet.context.session,
            hostViewController: MockPaymentResultDelegate(),
            apiClient: mock
        )
        let provider = try PaymentSheet.makeMethodProvider(
            context: context,
            configuration: sheet.configuration
        )
        let paymentVC = PaymentViewController(
            methodProvider: provider,
            configuration: sheet.configuration
        ) { _, _ in }
        paymentVC.loadViewIfNeeded()
        try await provider.getPaymentMethodTypes()

        #expect(paymentVC.uiContext.applePayButtonConfiguration.showsAsPrimaryButton == false)
        #expect(paymentVC.sectionProvider.effectiveLayout == .accordion)
        #expect(paymentVC.sections() == [.listTitle, .applePay, .accordion(.bottom)])
    }
}
