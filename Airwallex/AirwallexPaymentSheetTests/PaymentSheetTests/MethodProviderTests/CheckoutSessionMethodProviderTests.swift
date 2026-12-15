//
//  CheckoutSessionMethodProviderTests.swift
//  AirwallexPaymentSheetTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCore
@testable import AirwallexPayment
@testable import AirwallexPaymentSheet
import Combine
import Foundation
import Testing

@MainActor
@Suite
struct CheckoutSessionMethodProviderTests {
    @Test func readsCheckoutPayloadAndSkipsLegacyLists() async throws {
        let apiClient = MockAPIClient()
        let consent = PaymentConsent(
            id: "cst_1",
            paymentMethod: PaymentMethod(
                type: PaymentMethodKeys.card,
                id: "mtd_1",
                card: Card(last4: "1111", brand: "visa", fingerprint: "fp_1")
            ),
            status: .verified,
            nextTriggeredBy: .customer
        )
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
                    resources: .init()
                )
            ],
            consents: [consent]
        )
        let provider = makeProvider(response: response, apiClient: apiClient)

        try await provider.getPaymentMethodTypes()

        #expect(provider.methods.map(\.name) == ["card"])
        #expect(provider.methods.first?.displayName == "Card")
        #expect(provider.methods.first?.transactionMode == .oneOff)
        #expect(provider.methods.first?.cardSchemes == [.visa])
        #expect(provider.selectedMethod?.name == "card")
        let savedConsent = try #require(provider.consents.first)
        #expect(provider.consents.map(\.id) == ["cst_1"])
        #expect(savedConsent.status == .verified)
        #expect(savedConsent.nextTriggeredBy == .customer)
        #expect(savedConsent.paymentMethod?.id == "mtd_1")
        #expect(savedConsent.paymentMethod?.card?.brand == "visa")
        #expect(savedConsent.paymentMethod?.card?.last4 == "1111")
        #expect(savedConsent.paymentMethod?.card?.fingerprint == "fp_1")
        #expect(apiClient.getPaymentMethodTypes.requests.isEmpty)
        #expect(apiClient.getPaymentConsents.requests.isEmpty)
    }

    @Test func convertsResourcesAndCardSchemes() async throws {
        let response = makeResponse(
            methods: [
                PaymentMethodTypeConfig(
                    name: "card",
                    displayName: "Card",
                    transactionMode: .oneOff,
                    active: true,
                    cardSchemes: [.mastercard],
                    resources: .init(
                        hasSchema: false,
                        logoURL: URL(string: "https://example.com/card.png")
                    )
                ),
                PaymentMethodTypeConfig(
                    name: "ideal",
                    displayName: "iDEAL",
                    transactionMode: .oneOff,
                    resources: .init(hasSchema: true, logoURL: URL(string: "https://example.com/ideal.png"))
                )
            ]
        )
        let provider = makeProvider(response: response, apiClient: MockAPIClient())

        try await provider.getPaymentMethodTypes()

        #expect(provider.methods.map(\.name) == ["card", "ideal"])
        let card = try #require(provider.methods.first)
        let ideal = try #require(provider.methods.last)
        #expect(card.cardSchemes == [.mastercard])
        #expect(card.hasSchema == false)
        #expect(card.resources.logoURL == URL(string: "https://example.com/card.png"))
        #expect(ideal.displayName == "iDEAL")
        #expect(ideal.hasSchema == true)
        #expect(ideal.resources.logoURL == URL(string: "https://example.com/ideal.png"))
    }

    @Test func hidePaymentConsentsDropsSavedCards() async throws {
        let apiClient = MockAPIClient()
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
            consents: [
                PaymentConsent(
                    id: "cst_hidden",
                    paymentMethod: PaymentMethod(
                        type: PaymentMethodKeys.card,
                        id: "mtd_hidden",
                        card: Card(fingerprint: "fp_hidden")
                    ),
                    nextTriggeredBy: .customer
                )
            ]
        )
        let provider = makeProvider(response: response, apiClient: apiClient, hidePaymentConsents: true)

        try await provider.getPaymentMethodTypes()

        #expect(provider.consents.isEmpty)
        #expect(provider.methods.map(\.name) == ["card"])
        #expect(apiClient.getPaymentConsents.requests.isEmpty)
    }

    @Test func schemaLookupDoesNotCreatePaymentIntent() async throws {
        let apiClient = MockAPIClient()
        apiClient.getPaymentMethodSchema.handler = { request in
            GetPaymentMethodSchemaResponse(name: request.name)
        }
        let provider = makeProvider(response: makeResponse(), apiClient: apiClient)

        let details = try await provider.getPaymentMethodTypeDetails(name: "ideal")

        #expect(details.name == "ideal")
        #expect(apiClient.getPaymentMethodSchema.requests.map(\.name) == ["ideal"])
        #expect(apiClient.getPaymentMethodSchema.requests.first?.transactionMode == provider.session.transactionMode)
    }

    @Test func disableConsentUsesExistingAPI() async throws {
        let apiClient = MockAPIClient()
        apiClient.disablePaymentConsent.handler = { request in
            PaymentConsent(id: request.id)
        }
        let provider = makeProvider(response: makeResponse(), apiClient: apiClient)
        let consent = PaymentConsent(id: "cst_disable")
        provider.consents = [consent]

        try await provider.disable(consent: consent)

        #expect(apiClient.disablePaymentConsent.requests.map(\.id) == ["cst_disable"])
        #expect(provider.consents.isEmpty)
    }

    @Test func loadsCheckoutSessionBeforePublishingMethods() async throws {
        let apiClient = MockAPIClient()
        let methods = [
            PaymentMethodTypeConfig(
                name: "card",
                displayName: "Card",
                transactionMode: .oneOff,
                cardSchemes: [.visa],
                resources: .init()
            )
        ]
        let initialResponse = makeResponse(methods: methods)
        let refreshedResponse = makeResponse(
            methods: methods,
            ipCountryCode: nil,
            clientSecret: nil
        )
        apiClient.checkoutSessionRequest.handler = { _ in initialResponse }
        apiClient.checkoutSessionRetrieve.handler = { _ in refreshedResponse }
        let session = Session(checkoutToken: "checkout-token")
        let context = PaymentContext(session: session, hostViewController: nil, apiClient: apiClient)
        let provider = PaymentSheetMethodProvider(context: context)
        var events = [String]()
        let cancellable = provider.updatePublisher.sink { update in
            switch update {
            case .checkoutLoaded(let loaded):
                events.append("checkoutLoaded:\(loaded.clientSecret ?? "")")
            case .listUpdated:
                events.append(session.clientSecret ?? "")
                events.append("updated")
            case .methodSelected:
                events.append("selected")
            case .consentDeleted:
                events.append("deleted")
            }
        }

        try await provider.getPaymentMethodTypes()

        #expect(session.clientSecret == "secret")
        #expect(provider.supportedCardSchemes == [.visa])
        #expect(events == ["checkoutLoaded:secret", "secret", "updated"])
        #expect(apiClient.checkoutSessionRequest.requests.count == 1)
        #expect(apiClient.checkoutSessionRetrieve.requests.isEmpty)

        try await provider.getPaymentMethodTypes()

        #expect(apiClient.checkoutSessionRequest.requests.count == 1)
        #expect(apiClient.checkoutSessionRetrieve.requests.count == 1)
        #expect(session.clientSecret == "secret")
        #expect(session.countryCode == "AU")
        #expect(events == ["checkoutLoaded:secret", "secret", "updated", "secret", "updated"])
        _ = cancellable
    }

    @Test func disableConsentAndRefreshUsesRetrieveCheckoutSessionWithoutRestoringCard() async throws {
        let apiClient = MockAPIClient()
        let methods = [
            PaymentMethodTypeConfig(
                name: "card",
                displayName: "Card",
                transactionMode: .oneOff,
                cardSchemes: [.visa],
                resources: .init()
            )
        ]
        let consent = PaymentConsent(
            id: "cst_1",
            paymentMethod: PaymentMethod(
                type: PaymentMethodKeys.card,
                id: "mtd_1",
                card: Card(last4: "1111", brand: "visa", fingerprint: "fp_1")
            ),
            status: .verified,
            nextTriggeredBy: .customer
        )
        let initialResponse = makeResponse(methods: methods, consents: [consent])
        let refreshedResponse = makeResponse(
            methods: methods,
            consents: [],
            ipCountryCode: nil,
            clientSecret: nil
        )
        apiClient.checkoutSessionRequest.handler = { _ in initialResponse }
        apiClient.checkoutSessionRetrieve.handler = { _ in refreshedResponse }
        apiClient.disablePaymentConsent.handler = { request in
            PaymentConsent(id: request.id)
        }
        let provider = makeProvider(response: initialResponse, apiClient: apiClient)

        try await provider.getPaymentMethodTypes()
        #expect(provider.consents.map(\.id) == ["cst_1"])

        try await provider.disable(consent: consent)
        #expect(provider.consents.isEmpty)

        // Pull-to-refresh retrieves the updated checkout session from server
        try await provider.getPaymentMethodTypes()
        #expect(apiClient.checkoutSessionRequest.requests.count == 1)
        #expect(apiClient.checkoutSessionRetrieve.requests.count == 1)
        #expect(provider.consents.isEmpty)
        #expect(provider.session.clientSecret == "secret")
        #expect(provider.session.countryCode == "AU")
    }

    @Test func makeMethodProviderSelectsSheetProviderForCheckoutSession() throws {
        let response = makeResponse()
        let apiClient = MockAPIClient()
        let session = Session(checkoutToken: "checkout-token")
        session.apply(response)
        let context = PaymentContext(session: session, hostViewController: nil, apiClient: apiClient)
        var checkoutConfiguration = PaymentSheet.CheckoutConfiguration()
        checkoutConfiguration.hidePaymentConsents = true

        let provider = try PaymentSheet.makeMethodProvider(
            context: context,
            configuration: checkoutConfiguration.makeShellConfiguration()
        )

        let sheetProvider = try #require(provider as? PaymentSheetMethodProvider)
        #expect(sheetProvider.hidePaymentConsents == true)
        #expect(sheetProvider.orderedMethodsFilter == nil)
    }

    @Test func filtersOutNonVerifiedConsents() async throws {
        let verifiedConsent = PaymentConsent(
            id: "cst_verified",
            paymentMethod: PaymentMethod(
                type: PaymentMethodKeys.card,
                id: "mtd_verified",
                card: Card(last4: "1111", brand: "visa", fingerprint: "fp_1")
            ),
            status: .verified,
            nextTriggeredBy: .customer
        )
        let disabledConsent = PaymentConsent(
            id: "cst_disabled",
            paymentMethod: PaymentMethod(
                type: PaymentMethodKeys.card,
                id: "mtd_disabled",
                card: Card(last4: "2222", brand: "visa", fingerprint: "fp_2")
            ),
            status: .disabled,
            nextTriggeredBy: .customer
        )
        let pendingConsent = PaymentConsent(
            id: "cst_pending",
            paymentMethod: PaymentMethod(
                type: PaymentMethodKeys.card,
                id: "mtd_pending",
                card: Card(last4: "3333", brand: "visa", fingerprint: "fp_3")
            ),
            status: .pending,
            nextTriggeredBy: .customer
        )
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
            consents: [verifiedConsent, disabledConsent, pendingConsent]
        )
        let provider = makeProvider(response: response, apiClient: MockAPIClient())

        try await provider.getPaymentMethodTypes()

        #expect(provider.consents.map(\.id) == ["cst_verified"])
    }

    @Test func disableCITConsentFallsBackToMITConsent() async throws {
        let apiClient = MockAPIClient()
        apiClient.disablePaymentConsent.handler = { request in
            PaymentConsent(id: request.id)
        }
        let citConsent = PaymentConsent(
            id: "cst_cit",
            paymentMethod: PaymentMethod(
                type: PaymentMethodKeys.card,
                id: "mtd_1",
                card: Card(last4: "1111", brand: "visa", fingerprint: "fp_shared")
            ),
            status: .verified,
            nextTriggeredBy: .customer
        )
        let mitConsent = PaymentConsent(
            id: "cst_mit",
            paymentMethod: PaymentMethod(
                type: PaymentMethodKeys.card,
                id: "mtd_2",
                card: Card(last4: "1111", brand: "visa", fingerprint: "fp_shared")
            ),
            status: .verified,
            nextTriggeredBy: .merchant
        )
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
            consents: [citConsent, mitConsent]
        )
        let provider = makeProvider(response: response, apiClient: apiClient)

        try await provider.getPaymentMethodTypes()
        #expect(provider.consents.map(\.id) == ["cst_cit"])

        try await provider.disable(consent: citConsent)
        #expect(provider.consents.map(\.id) == ["cst_mit"])

        try await provider.disable(consent: mitConsent)
        #expect(provider.consents.isEmpty)
    }

    @Test func deduplicatesMethodsCaseInsensitively() async throws {
        let response = makeResponse(
            methods: [
                PaymentMethodTypeConfig(
                    name: "IDEAL",
                    displayName: "iDEAL",
                    transactionMode: .oneOff,
                    resources: .init(hasSchema: true)
                ),
                PaymentMethodTypeConfig(
                    name: "ideal",
                    displayName: "iDEAL Duplicate",
                    transactionMode: .oneOff,
                    resources: .init(hasSchema: true)
                )
            ]
        )
        let provider = makeProvider(response: response, apiClient: MockAPIClient())

        try await provider.getPaymentMethodTypes()

        #expect(provider.methods.map(\.name) == ["IDEAL"])
        #expect(provider.methods.first?.displayName == "iDEAL")
    }

    @Test func selectsApplePayBasedOnPrimaryButtonConfiguration() async throws {
        let response = makeResponse(
            methods: [
                PaymentMethodTypeConfig(
                    name: PaymentMethodKeys.applePay,
                    displayName: "Apple Pay",
                    transactionMode: .oneOff,
                    resources: .init()
                ),
                PaymentMethodTypeConfig(
                    name: PaymentMethodKeys.card,
                    displayName: "Card",
                    transactionMode: .oneOff,
                    cardSchemes: [.visa],
                    resources: .init()
                )
            ]
        )

        let primaryProvider = makeProvider(
            response: response,
            apiClient: MockAPIClient(),
            applePayOptions: ApplePayOptions(merchantIdentifier: "merchant.id"),
            isApplePayShownAsPrimaryButton: true
        )
        try await primaryProvider.getPaymentMethodTypes()
        #expect(primaryProvider.selectedMethod?.name == PaymentMethodKeys.card)

        let inlineProvider = makeProvider(
            response: response,
            apiClient: MockAPIClient(),
            applePayOptions: ApplePayOptions(merchantIdentifier: "merchant.id"),
            isApplePayShownAsPrimaryButton: false
        )
        try await inlineProvider.getPaymentMethodTypes()
        #expect(inlineProvider.selectedMethod?.name == PaymentMethodKeys.applePay)
    }

    private func makeProvider(
        response: CheckoutSessionResponse,
        apiClient: MockAPIClient,
        applePayOptions: ApplePayOptions? = nil,
        isApplePayShownAsPrimaryButton: Bool = true,
        hidePaymentConsents: Bool = false
    ) -> PaymentSheetMethodProvider {
        apiClient.checkoutSessionRequest.handler = { _ in response }
        let session = Session(checkoutToken: "checkout-token", applePayOptions: applePayOptions)
        let context = PaymentContext(session: session, hostViewController: nil, apiClient: apiClient)
        return PaymentSheetMethodProvider(
            context: context,
            isApplePayShownAsPrimaryButton: isApplePayShownAsPrimaryButton,
            hidePaymentConsents: hidePaymentConsents
        )
    }

    private func makeResponse(
        methods: [PaymentMethodTypeConfig]? = nil,
        consents: [PaymentConsent]? = nil,
        ipCountryCode: String? = "AU",
        clientSecret: String? = "secret"
    ) -> CheckoutSessionResponse {
        CheckoutSessionResponse(
            sellerId: "seller",
            mode: .payment,
            status: .requested,
            expiresAt: "2026-10-26T00:00:00Z",
            configuration: .init(),
            dataCollection: .init(),
            currency: "AUD",
            ipCountryCode: ipCountryCode,
            clientSecret: clientSecret,
            customerId: "cus_1",
            availablePaymentMethods: methods,
            paymentConsentList: consents
        )
    }
}
