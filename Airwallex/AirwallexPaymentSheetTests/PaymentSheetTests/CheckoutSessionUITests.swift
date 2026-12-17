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
@Suite(.serialized)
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

    // MARK: - Analytics Timing

    @Test func launchFieldsHandlesElementTypesAndSessionKinds() {
        let intentSession = TestSessionFactory.session()
        let checkoutSession = Session(checkoutToken: makeJWT(payload: ["resource_id": "seller_1:bco_fields"]))

        var sheetConfig = PaymentSheet.Configuration()
        sheetConfig.layout = .accordion
        sheetConfig.applePayButton.showsAsPrimaryButton = false

        let intentFields = PaymentSheet.launchFields(
            launchType: "hpp",
            configuration: sheetConfig,
            session: intentSession
        )
        #expect(intentFields[.launchType] as? String == "hpp")
        #expect(intentFields[.showsApplePayAsPrimaryButton] as? Bool == false)
        #expect(intentFields[.layout] as? String == "accordion")
        #expect(intentFields[.paymentMethod] == nil)

        let checkoutFields = PaymentSheet.launchFields(
            launchType: "hpp",
            configuration: sheetConfig,
            session: checkoutSession
        )
        #expect(checkoutFields[.launchType] as? String == "hpp")
        #expect(checkoutFields[.showsApplePayAsPrimaryButton] as? Bool == false)
        #expect(checkoutFields[.layout] == nil)

        var addCardConfig = PaymentSheet.Configuration()
        addCardConfig.elementType = .addCard
        let addCardFields = PaymentSheet.launchFields(
            launchType: "embedded_element",
            configuration: addCardConfig,
            session: intentSession
        )
        #expect(addCardFields[.launchType] as? String == "embedded_element")
        #expect(addCardFields[.paymentMethod] as? String == PaymentMethodKeys.card)
        #expect(addCardFields[.layout] == nil)
        #expect(addCardFields[.showsApplePayAsPrimaryButton] == nil)

        var componentConfig = PaymentSheet.Configuration()
        componentConfig.elementType = .component(" ideal ")
        let componentFields = PaymentSheet.launchFields(
            launchType: "hpp",
            configuration: componentConfig,
            session: intentSession
        )
        #expect(componentFields[.launchType] as? String == "hpp")
        #expect(componentFields[.paymentMethod] as? String == "ideal")

        var blankComponentConfig = PaymentSheet.Configuration()
        blankComponentConfig.elementType = .component("   ")
        let blankComponentFields = PaymentSheet.launchFields(
            launchType: "hpp",
            configuration: blankComponentConfig,
            session: intentSession
        )
        #expect(blankComponentFields[.launchType] as? String == "hpp")
        #expect(blankComponentFields[.paymentMethod] == nil)
    }

    @Test func checkoutSheetInitAndLaunchFailureCarryLaunchFieldsWithoutShellLayout() throws {
        PaymentContext.resetConfigurationForTesting()
        try PaymentContext.configure(mode: .preview)
        let tracker = UITestFakeTracker()
        let logger = AnalyticsLogger.shared
        logger.updateTracker(mode: .preview, tracker: tracker)
        logger.recordsWhileTesting = true
        defer {
            logger.recordsWhileTesting = false
            PaymentContext.resetConfigurationForTesting()
        }

        var checkoutConfig = PaymentSheet.CheckoutConfiguration()
        checkoutConfig.applePayButton.showsAsPrimaryButton = false
        let token = makeJWT(payload: ["resource_id": "seller_1:bco_sheet_fail"])
        let sheet = PaymentSheet(checkoutToken: token, configuration: checkoutConfig) { _, _ in }

        let error = #expect(throws: AirwallexError.self) {
            try sheet.launch(from: UIViewController(), style: .push)
        }
        #expect(error?.code == .invalidViewHierarchy)

        let errorEvent = try #require(tracker.errorEvents.first)
        #expect(errorEvent.info["launchType"] as? String == "hpp")
        #expect(errorEvent.info["showsApplePayAsPrimaryButton"] as? Bool == false)
        #expect(errorEvent.info["checkoutSessionId"] as? String == "bco_sheet_fail")
        #expect(errorEvent.info["layout"] == nil)
        #expect(errorEvent.info["transactionMode"] == nil)
        #expect(errorEvent.info["expressCheckout"] == nil)
    }

    @Test func checkoutElementBindsLaunchFieldsOnFailureAndResolvedLayoutOnSuccess() async throws {
        PaymentContext.resetConfigurationForTesting()
        try PaymentContext.configure(mode: .preview)
        let tracker = UITestFakeTracker()
        let logger = AnalyticsLogger.shared
        logger.updateTracker(mode: .preview, tracker: tracker)
        logger.recordsWhileTesting = true
        defer {
            logger.recordsWhileTesting = false
            PaymentContext.resetConfigurationForTesting()
        }

        var checkoutConfig = PaymentSheet.CheckoutConfiguration()
        checkoutConfig.applePayButton.showsAsPrimaryButton = false

        // Failure before checkout session loads: carries launchType & checkoutSessionId, omits shell layout
        let failingMock = MockAPIClient()
        failingMock.checkoutSessionRequest.handler = { _ in
            throw AirwallexError(code: .networkError, message: "Offline")
        }
        let failingToken = makeJWT(payload: ["resource_id": "seller_1:bco_elem_fail"])
        _ = await #expect(throws: AirwallexError.self) {
            try await PaymentElement(
                session: Session(checkoutToken: failingToken),
                configuration: checkoutConfig.makeShellConfiguration(),
                delegate: host,
                apiClient: failingMock
            )
        }
        let errorEvent = try #require(tracker.errorEvents.first)
        #expect(errorEvent.info["launchType"] as? String == "embedded_element")
        #expect(errorEvent.info["showsApplePayAsPrimaryButton"] as? Bool == false)
        #expect(errorEvent.info["checkoutSessionId"] as? String == "bco_elem_fail")
        #expect(errorEvent.info["layout"] == nil)
        #expect(errorEvent.info["transactionMode"] == nil)
        #expect(errorEvent.info["expressCheckout"] == nil)

        // Success: refreshCheckoutSession binds server-resolved layout & transactionMode before payment_launched
        let successMock = MockAPIClient()
        successMock.checkoutSessionRequest.handler = { _ in
            makeResponse(
                methods: [
                    PaymentMethodTypeConfig(
                        name: "card",
                        displayName: "Card",
                        transactionMode: .oneOff,
                        cardSchemes: [.visa],
                        resources: .init()
                    )
                ],
                uiOptions: .init(layout: .init(type: .accordion))
            )
        }
        let successToken = makeJWT(payload: ["resource_id": "seller_1:bco_elem_ok"])
        _ = try await PaymentElement(
            session: Session(checkoutToken: successToken),
            configuration: checkoutConfig.makeShellConfiguration(),
            delegate: host,
            apiClient: successMock
        )
        let launched = try #require(tracker.infoEvents.first { $0.name == "payment_launched" })
        #expect(launched.info["launchType"] as? String == "embedded_element")
        #expect(launched.info["showsApplePayAsPrimaryButton"] as? Bool == false)
        #expect(launched.info["checkoutSessionId"] as? String == "bco_elem_ok")
        #expect(launched.info["transactionMode"] as? String == "oneoff")
        #expect(launched.info["layout"] as? String == "accordion")
        #expect(launched.info["expressCheckout"] == nil)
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

    private func makeJWT(payload: [String: Any]) -> String {
        let data = try! JSONSerialization.data(withJSONObject: payload)
        let encoded = data
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return "eyJhbGciOiJIUzI1NiJ9.\(encoded).signature"
    }
}

private final class UITestFakeTracker: AnalyticsTracking {
    var extraCommonData: [String: Any] = [:]
    var infoEvents: [(name: String, info: [String: Any])] = []
    var errorEvents: [(name: String, info: [String: Any])] = []

    func info(eventName: String, extraInfo: [String: Any]) {
        infoEvents.append((eventName, extraInfo))
    }

    func error(eventName: String, extraInfo: [String: Any]) {
        errorEvents.append((eventName, extraInfo))
    }
}
