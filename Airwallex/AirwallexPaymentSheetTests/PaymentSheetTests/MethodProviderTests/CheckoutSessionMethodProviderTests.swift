//
//  CheckoutSessionMethodProviderTests.swift
//  AirwallexPaymentSheetTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexCoreSwift
@testable import AirwallexPayment
@testable import AirwallexPaymentSheet
import Combine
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
                    transactionMode: TransactionMode.oneOff,
                    cardSchemes: ["visa"],
                    resources: .init()
                ),
                PaymentMethodTypeConfig(
                    name: "ideal",
                    displayName: "iDEAL",
                    transactionMode: TransactionMode.oneOff,
                    resources: .init()
                )
            ],
            consents: [consent]
        )
        let provider = makeProvider(response: response, apiClient: apiClient)

        try await provider.getPaymentMethodTypes()

        #expect(provider.methods.map(\.name) == ["card"])
        #expect(provider.methods.first?.displayName == "Card")
        #expect(provider.methods.first?.transactionMode == TransactionMode.oneOff)
        #expect(provider.methods.first?.cardSchemes.map(\.name) == ["visa"])
        #expect(provider.selectedMethod?.name == "card")
        let savedConsent = try #require(provider.consents.first)
        #expect(provider.consents.map(\.id) == ["cst_1"])
        #expect(savedConsent.status == "VERIFIED")
        #expect(savedConsent.nextTriggeredBy == NextTriggerBy.customer.rawValue)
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
                    transactionMode: TransactionMode.oneOff,
                    active: true,
                    cardSchemes: ["mastercard"],
                    resources: .init(
                        hasSchema: false,
                        logoURL: URL(string: "https://example.com/card.png")
                    )
                ),
                PaymentMethodTypeConfig(
                    name: "ideal",
                    displayName: "iDEAL",
                    transactionMode: TransactionMode.oneOff,
                    resources: .init(hasSchema: true, logoURL: URL(string: "https://example.com/ideal.png"))
                )
            ]
        )
        let provider = makeProvider(response: response, apiClient: MockAPIClient())

        try await provider.getPaymentMethodTypes()

        #expect(provider.methods.map(\.name) == ["card", "ideal"])
        let card = try #require(provider.methods.first)
        let ideal = try #require(provider.methods.last)
        #expect(card.cardSchemes.map(\.name) == ["mastercard", "maestro"])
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
                    transactionMode: TransactionMode.oneOff,
                    cardSchemes: ["visa"],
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
            let response = AWXGetPaymentMethodTypeResponse()
            response.name = request.name
            return response
        }
        let provider = makeProvider(response: makeResponse(), apiClient: apiClient)

        let details = try await provider.getPaymentMethodTypeDetails(name: "ideal")

        #expect(details.name == "ideal")
        #expect(apiClient.getPaymentMethodSchema.requests.map(\.name) == ["ideal"])
        #expect(apiClient.getPaymentMethodSchema.requests.first?.transactionMode == provider.session.transactionMode)
    }

    @Test func disableConsentUsesExistingAPI() async throws {
        let apiClient = MockAPIClient()
        apiClient.disablePaymentConsent.handler = { _ in }
        let provider = makeProvider(response: makeResponse(), apiClient: apiClient)
        let consent = AWXPaymentConsent()
        consent.id = "cst_disable"
        provider.consents = [consent]

        try await provider.disable(consent: consent)

        #expect(apiClient.disablePaymentConsent.requests.map(\.id) == ["cst_disable"])
        #expect(provider.consents.isEmpty)
    }

    @Test func loadsCheckoutSessionBeforePublishingMethods() async throws {
        let apiClient = MockAPIClient()
        let response = makeResponse(
            methods: [
                PaymentMethodTypeConfig(
                    name: "card",
                    displayName: "Card",
                    transactionMode: TransactionMode.oneOff,
                    cardSchemes: ["visa"],
                    resources: .init()
                )
            ]
        )
        apiClient.checkoutSessionRequest.handler = { _ in response }
        let session = Session(checkoutToken: "checkout-token")
        let context = PaymentContext(session: session, hostViewController: nil, apiClient: apiClient)
        let provider = CheckoutSessionMethodProvider(context: context)
        var events = [String]()
        provider.onCheckoutLoaded = { loaded in
            events.append(loaded.clientSecret ?? "")
        }
        let cancellable = provider.updatePublisher.sink { update in
            if case .listUpdated = update {
                events.append("updated")
            }
        }

        try await provider.getPaymentMethodTypes()

        #expect(session.checkoutSession == response)
        #expect(events == ["secret", "updated"])
        #expect(apiClient.checkoutSessionRequest.requests.count == 1)
        try await provider.getPaymentMethodTypes()
        #expect(apiClient.checkoutSessionRequest.requests.count == 1)
        _ = cancellable
    }

    @Test func makeMethodProviderSelectsCheckoutProvider() throws {
        let response = makeResponse()
        let apiClient = MockAPIClient()
        let session = Session(checkoutToken: "checkout-token")
        session.apply(response)
        let context = PaymentContext(session: session, hostViewController: nil, apiClient: apiClient)
        var configuration = PaymentSheet.Configuration()
        configuration.elementType = .component
        configuration.paymentMethodName = PaymentMethodKeys.card
        configuration.hidePaymentConsents = true

        let provider = try PaymentSheet.makeMethodProvider(context: context, configuration: configuration)

        let checkoutProvider = try #require(provider as? CheckoutSessionMethodProvider)
        #expect(checkoutProvider.hidePaymentConsents == true)
    }

    private func makeProvider(
        response: CheckoutSessionResponse,
        apiClient: MockAPIClient,
        hidePaymentConsents: Bool = false
    ) -> CheckoutSessionMethodProvider {
        let session = Session(checkoutToken: "checkout-token")
        session.apply(response)
        let context = PaymentContext(session: session, hostViewController: nil, apiClient: apiClient)
        return CheckoutSessionMethodProvider(
            context: context,
            hidePaymentConsents: hidePaymentConsents
        )
    }

    private func makeResponse(
        methods: [PaymentMethodTypeConfig]? = nil,
        consents: [PaymentConsent]? = nil
    ) -> CheckoutSessionResponse {
        CheckoutSessionResponse(
            sellerId: "seller",
            uiMode: "HOSTED",
            mode: .payment,
            status: .requested,
            expiresAt: "2026-10-26T00:00:00Z",
            configuration: .init(),
            dataCollection: .init(),
            currency: "AUD",
            ipCountryCode: "AU",
            clientSecret: "secret",
            customerId: "cus_1",
            availablePaymentMethods: methods,
            paymentConsentList: consents
        )
    }
}
