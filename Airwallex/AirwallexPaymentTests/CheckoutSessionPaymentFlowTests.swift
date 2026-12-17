//
//  CheckoutSessionPaymentFlowTests.swift
//  AirwallexPaymentTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCore
@testable import AirwallexPayment
import Foundation
import PassKit
import Testing

@Suite(.serialized)
@MainActor
struct CheckoutSessionPaymentFlowTests {

    private let testCard = Card(
        number: "4242424242424242",
        expiryMonth: "12",
        expiryYear: "2030",
        cvc: "123"
    )

    // MARK: - New Card Payment Flow

    @Test func newCardSetupOmitsPaymentConsentOnWire() async throws {
        let (provider, apiClient) = makeCardProvider(mode: .setup, saveMode: nil, nextTriggeredBy: .merchant)

        let result = await provider.confirmIntentWithCard(testCard, saveCard: false)
        #expect(result.isSuccess)

        let json = try encodedBody(of: try #require(apiClient.confirmCheckoutSession.requests.last))
        #expect(json["paymentConsent"] == nil)
    }

    @Test func newCardPaymentEnabledOmitsPaymentConsentOnWire() async throws {
        let (provider, apiClient) = makeCardProvider(mode: .payment, saveMode: .enabled, nextTriggeredBy: .merchant)

        let result = await provider.confirmIntentWithCard(testCard, saveCard: false)
        #expect(result.isSuccess)

        let json = try encodedBody(of: try #require(apiClient.confirmCheckoutSession.requests.last))
        #expect(json["paymentConsent"] == nil)
    }

    @Test func newCardPaymentCollectConsentMerchantCheckedSendsMerchantConsent() async throws {
        let (provider, apiClient) = makeCardProvider(mode: .payment, saveMode: .collectConsent, nextTriggeredBy: .merchant)

        let result = await provider.confirmIntentWithCard(testCard, saveCard: true)
        #expect(result.isSuccess)

        let json = try encodedBody(of: try #require(apiClient.confirmCheckoutSession.requests.last))
        let consent = try #require(json["paymentConsent"] as? [String: Any])
        #expect(consent["nextTriggeredBy"] as? String == "merchant")
    }

    @Test func newCardPaymentCollectConsentCustomerCheckedSendsCustomerConsent() async throws {
        let (provider, apiClient) = makeCardProvider(mode: .payment, saveMode: .collectConsent, nextTriggeredBy: .customer)

        let result = await provider.confirmIntentWithCard(testCard, saveCard: true)
        #expect(result.isSuccess)

        let json = try encodedBody(of: try #require(apiClient.confirmCheckoutSession.requests.last))
        let consent = try #require(json["paymentConsent"] as? [String: Any])
        #expect(consent["nextTriggeredBy"] as? String == "customer")
    }

    @Test func newCardPaymentCollectConsentUncheckedOmitsPaymentConsent() async throws {
        let (provider, apiClient) = makeCardProvider(mode: .payment, saveMode: .collectConsent, nextTriggeredBy: .merchant)

        let result = await provider.confirmIntentWithCard(testCard, saveCard: false)
        #expect(result.isSuccess)

        let json = try encodedBody(of: try #require(apiClient.confirmCheckoutSession.requests.last))
        #expect(json["paymentConsent"] == nil)
    }

    @Test func newCardPaymentEnabledIgnoresSaveCardTrueAndOmitsPaymentConsentOnWire() async throws {
        let (provider, apiClient) = makeCardProvider(mode: .payment, saveMode: .enabled, nextTriggeredBy: .merchant)

        let result = await provider.confirmIntentWithCard(testCard, saveCard: true)
        #expect(result.isSuccess)

        let json = try encodedBody(of: try #require(apiClient.confirmCheckoutSession.requests.last))
        #expect(json["paymentConsent"] == nil)
    }

    @Test func newCardSetupIgnoresSaveCardTrueAndOmitsPaymentConsentOnWire() async throws {
        let (provider, apiClient) = makeCardProvider(mode: .setup, saveMode: nil, nextTriggeredBy: .merchant)

        let result = await provider.confirmIntentWithCard(testCard, saveCard: true)
        #expect(result.isSuccess)

        let json = try encodedBody(of: try #require(apiClient.confirmCheckoutSession.requests.last))
        #expect(json["paymentConsent"] == nil)
    }

    @Test func newCardPaymentDisabledIgnoresSaveCardTrueAndOmitsPaymentConsent() async throws {
        let (provider, apiClient) = makeCardProvider(mode: .payment, saveMode: .disabled, nextTriggeredBy: .merchant)

        let result = await provider.confirmIntentWithCard(testCard, saveCard: true)
        #expect(result.isSuccess)

        let json = try encodedBody(of: try #require(apiClient.confirmCheckoutSession.requests.last))
        #expect(json["paymentConsent"] == nil)
    }

    // MARK: - Saved Card Consent Flow

    @Test func savedCardSetupSendsMethodIdAndOmitsPaymentConsent() async throws {
        let (provider, apiClient) = makeCardProvider(mode: .setup, saveMode: nil, nextTriggeredBy: .merchant)
        let consent = makeSavedConsent(id: "cst_1", methodId: "mtd_1", nextTriggeredBy: .customer)

        let result = await provider.confirmIntentWithConsent(consent)
        #expect(result.isSuccess)

        let json = try encodedBody(of: try #require(apiClient.confirmCheckoutSession.requests.last))
        #expect(json["paymentConsent"] == nil)
        #expect(json["paymentConsentId"] == nil)
        let method = try #require(json["paymentMethod"] as? [String: Any])
        #expect(method["id"] as? String == "mtd_1")
    }

    @Test func savedCardPaymentEnabledSendsMethodIdAndOmitsPaymentConsent() async throws {
        let (provider, apiClient) = makeCardProvider(mode: .payment, saveMode: .enabled, nextTriggeredBy: .customer)
        let consent = makeSavedConsent(id: "cst_1", methodId: "mtd_1", nextTriggeredBy: .customer)

        let result = await provider.confirmIntentWithConsent(consent)
        #expect(result.isSuccess)

        let json = try encodedBody(of: try #require(apiClient.confirmCheckoutSession.requests.last))
        #expect(json["paymentConsent"] == nil)
        #expect(json["paymentConsentId"] == nil)
        let method = try #require(json["paymentMethod"] as? [String: Any])
        #expect(method["id"] as? String == "mtd_1")
    }

    @Test func savedCardPaymentCollectConsentMerchantCreatesMITConsent() async throws {
        let (provider, apiClient) = makeCardProvider(mode: .payment, saveMode: .collectConsent, nextTriggeredBy: .merchant)
        let consent = makeSavedConsent(id: "cst_1", methodId: "mtd_1", nextTriggeredBy: .customer)

        let result = await provider.confirmIntentWithConsent(consent)
        #expect(result.isSuccess)

        let json = try encodedBody(of: try #require(apiClient.confirmCheckoutSession.requests.last))
        #expect(json["paymentConsentId"] == nil)
        let method = try #require(json["paymentMethod"] as? [String: Any])
        #expect(method["id"] as? String == "mtd_1")
        let paymentConsent = try #require(json["paymentConsent"] as? [String: Any])
        #expect(paymentConsent["nextTriggeredBy"] as? String == "merchant")
    }

    @Test func savedCardPaymentCollectConsentMerchantRequiresMethodId() {
        let session = makeCheckoutSession(mode: .payment, saveMode: .collectConsent, nextTriggeredBy: .merchant)
        let consent = makeSavedConsent(id: "cst_1", methodId: nil, nextTriggeredBy: .customer)

        #expect(throws: AirwallexError.self) {
            try CardProvider.validate(consent: consent, session: session)
        }
    }

    @Test func savedCardPaymentCollectConsentCustomerReusesCITConsent() async throws {
        let (provider, apiClient) = makeCardProvider(mode: .payment, saveMode: .collectConsent, nextTriggeredBy: .customer)
        let consent = makeSavedConsent(id: "cst_cit", methodId: "mtd_1", nextTriggeredBy: .customer)

        let result = await provider.confirmIntentWithConsent(consent)
        #expect(result.isSuccess)

        let json = try encodedBody(of: try #require(apiClient.confirmCheckoutSession.requests.last))
        #expect(json["paymentConsentId"] as? String == "cst_cit")
        #expect(json["paymentConsent"] == nil)
    }

    @Test func savedCardPaymentDisabledConvertsMITToCIT() async throws {
        let (provider, apiClient) = makeCardProvider(mode: .payment, saveMode: .disabled, nextTriggeredBy: nil)
        let consent = makeSavedConsent(id: "cst_mit", methodId: "mtd_1", nextTriggeredBy: .merchant)

        let result = await provider.confirmIntentWithConsent(consent)
        #expect(result.isSuccess)

        let json = try encodedBody(of: try #require(apiClient.confirmCheckoutSession.requests.last))
        #expect(json["paymentConsentId"] == nil)
        let method = try #require(json["paymentMethod"] as? [String: Any])
        #expect(method["id"] as? String == "mtd_1")
        let paymentConsent = try #require(json["paymentConsent"] as? [String: Any])
        #expect(paymentConsent["nextTriggeredBy"] as? String == "customer")
    }

    // MARK: - Apple Pay Flow

    @Test func applePayValidationMatchesFlowchart() {
        let methodType = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.applePay,
            displayName: "Apple Pay",
            transactionMode: .recurring,
            active: true,
            resources: .init(hasSchema: false, logoURL: nil)
        )

        let setupCIT = makeCheckoutSession(mode: .setup, saveMode: nil, nextTriggeredBy: .customer, includeApplePay: true)
        #expect(throws: AirwallexError.self) {
            try ApplePayProvider.validate(paymentMethodType: methodType, session: setupCIT)
        }

        let setupOmitted = makeCheckoutSession(mode: .setup, saveMode: nil, nextTriggeredBy: nil, includeApplePay: true)
        #expect(throws: Never.self) {
            try ApplePayProvider.validate(paymentMethodType: methodType, session: setupOmitted)
        }

        let paymentEnabledCIT = makeCheckoutSession(mode: .payment, saveMode: .enabled, nextTriggeredBy: .customer, includeApplePay: true)
        #expect(throws: AirwallexError.self) {
            try ApplePayProvider.validate(paymentMethodType: methodType, session: paymentEnabledCIT)
        }

        let paymentEnabledOmitted = makeCheckoutSession(mode: .payment, saveMode: .enabled, nextTriggeredBy: nil, includeApplePay: true)
        #expect(throws: AirwallexError.self) {
            try ApplePayProvider.validate(paymentMethodType: methodType, session: paymentEnabledOmitted)
        }
    }

    @Test func applePayConfirmCheckoutSessionOmitsPaymentConsentOnWire() async throws {
        let session = makeCheckoutSession(mode: .payment, saveMode: .enabled, nextTriggeredBy: .merchant, includeApplePay: true)
        let apiClient = MockAPIClient()
        apiClient.confirmCheckoutSession.handler = { _ in
            ConfirmCheckoutResponse(
                amount: 50,
                currency: "USD",
                status: .completed,
                paymentStatus: .paid,
                paymentIntent: PaymentIntent(id: "int_ap", status: .succeeded)
            )
        }
        let context = PaymentContext(session: session, apiClient: apiClient)
        let provider = ApplePayProvider(context: context)

        let request = try await provider.createConfirmIntentRequest(
            method: PaymentMethod(type: PaymentMethodKeys.applePay),
            consentId: nil,
            consentOptions: session.paymentConsentOptions
        )

        let json = try encodedBody(of: request)
        #expect(json["paymentConsent"] == nil)
    }

    // MARK: - LPM Flow

    @Test func lpmSetupEncodesMerchantPaymentConsent() async throws {
        let (provider, apiClient) = makeLPMProvider(mode: .setup, saveMode: nil, nextTriggeredBy: .merchant)

        let result = await provider.confirmPaymentIntent(with: "klarna", additionalInfo: nil)
        #expect(result.isSuccess)

        let json = try encodedBody(of: try #require(apiClient.confirmCheckoutSession.requests.last))
        let paymentConsent = try #require(json["paymentConsent"] as? [String: Any])
        #expect(paymentConsent["nextTriggeredBy"] as? String == "merchant")
    }

    @Test func lpmPaymentEnabledEncodesMerchantPaymentConsent() async throws {
        let (provider, apiClient) = makeLPMProvider(mode: .payment, saveMode: .enabled, nextTriggeredBy: .customer)

        let result = await provider.confirmPaymentIntent(with: "klarna", additionalInfo: nil)
        #expect(result.isSuccess)

        let json = try encodedBody(of: try #require(apiClient.confirmCheckoutSession.requests.last))
        let paymentConsent = try #require(json["paymentConsent"] as? [String: Any])
        #expect(paymentConsent["nextTriggeredBy"] as? String == "merchant")
    }

    @Test func lpmPaymentCollectConsentOmitsPaymentConsent() async throws {
        let (provider, apiClient) = makeLPMProvider(mode: .payment, saveMode: .collectConsent, nextTriggeredBy: .merchant)

        let result = await provider.confirmPaymentIntent(with: "klarna", additionalInfo: nil)
        #expect(result.isSuccess)

        let json = try encodedBody(of: try #require(apiClient.confirmCheckoutSession.requests.last))
        #expect(json["paymentConsent"] == nil)
    }

    @Test func lpmGuestOmitsPaymentConsent() async throws {
        let (provider, apiClient) = makeLPMProvider(mode: .payment, saveMode: .enabled, nextTriggeredBy: .merchant, customerId: nil)

        let result = await provider.confirmPaymentIntent(with: "klarna", additionalInfo: nil)
        #expect(result.isSuccess)

        let json = try encodedBody(of: try #require(apiClient.confirmCheckoutSession.requests.last))
        #expect(json["paymentConsent"] == nil)
    }

    // MARK: - Analytics

    @Test func checkoutConfirmPropagatesPaymentIntentIdToAnalytics() async throws {
        PaymentContext.resetConfigurationForTesting()
        try PaymentContext.configure(mode: .preview)
        let tracker = CheckoutFlowFakeTracker()
        let logger = AnalyticsLogger.shared
        logger.updateTracker(mode: .preview, tracker: tracker)
        logger.recordsWhileTesting = true
        defer {
            logger.recordsWhileTesting = false
            PaymentContext.resetConfigurationForTesting()
        }

        let token = makeJWT(payload: ["resource_id": "seller_1:bco_flow"])
        let session = makeCheckoutSession(
            checkoutToken: token,
            mode: .payment,
            saveMode: .collectConsent,
            nextTriggeredBy: .customer
        )
        let apiClient = MockAPIClient()
        apiClient.confirmCheckoutSession.handler = { _ in
            ConfirmCheckoutResponse(
                amount: 50,
                currency: "USD",
                status: .completed,
                paymentStatus: .paid,
                paymentIntent: PaymentIntent(id: "int_card_confirmed", status: .succeeded)
            )
        }
        let context = PaymentContext(session: session, apiClient: apiClient)
        let provider = CardProvider(context: context)

        let result = await provider.confirmIntentWithCard(testCard, saveCard: false)
        #expect(result.isSuccess)

        context.analytics.log(action: .paymentSuccess)
        #expect(tracker.infoEvents.count == 1)
        #expect(tracker.infoEvents[0].info["checkoutSessionId"] as? String == "bco_flow")
        #expect(tracker.infoEvents[0].info["paymentIntentId"] as? String == "int_card_confirmed")
        #expect(tracker.infoEvents[0].info["expressCheckout"] == nil)
    }

    @Test func startCardPaymentBindsAPILaunchFieldsAndSyncsCheckoutSessionFields() async throws {
        PaymentContext.resetConfigurationForTesting()
        try PaymentContext.configure(mode: .preview)
        let tracker = CheckoutFlowFakeTracker()
        let logger = AnalyticsLogger.shared
        logger.updateTracker(mode: .preview, tracker: tracker)
        logger.recordsWhileTesting = true
        defer {
            logger.recordsWhileTesting = false
            PaymentContext.resetConfigurationForTesting()
        }

        let token = makeJWT(payload: ["resource_id": "seller_1:bco_api"])
        let session = Session(checkoutToken: token)
        let apiClient = MockAPIClient()
        apiClient.checkoutSessionRequest.handler = { _ in
            CheckoutSessionResponse(
                sellerId: "seller_1",
                mode: .payment,
                status: .requested,
                expiresAt: "2026-12-31T23:59:59Z",
                configuration: .init(),
                dataCollection: .init(),
                amount: 50,
                currency: "USD",
                ipCountryCode: "US",
                clientSecret: "pa-secret",
                customerId: "cus_checkout",
                uiOptions: .init(layout: .init(type: .accordion))
            )
        }
        apiClient.confirmCheckoutSession.handler = { _ in
            ConfirmCheckoutResponse(
                amount: 50,
                currency: "USD",
                status: .completed,
                paymentStatus: .paid,
                paymentIntent: PaymentIntent(id: "int_api_confirmed", status: .succeeded)
            )
        }

        let context = PaymentContext(session: session, apiClient: apiClient)
        let result = await context.startCardPayment(with: testCard)
        #expect(result.isSuccess)

        let launched = try #require(tracker.infoEvents.first { $0.name == "payment_launched" })
        #expect(launched.info["launchType"] as? String == "api")
        #expect(launched.info["paymentMethod"] as? String == PaymentMethodKeys.card)
        #expect(launched.info["checkoutSessionId"] as? String == "bco_api")
        #expect(launched.info["expressCheckout"] == nil)
        #expect(launched.info["transactionMode"] == nil)
        #expect(launched.info["layout"] == nil)

        let succeeded = try #require(tracker.infoEvents.first { $0.name == "payment_success" })
        #expect(succeeded.info["launchType"] as? String == "api")
        #expect(succeeded.info["paymentMethod"] as? String == PaymentMethodKeys.card)
        #expect(succeeded.info["checkoutSessionId"] as? String == "bco_api")
        #expect(succeeded.info["transactionMode"] as? String == "oneoff")
        #expect(succeeded.info["layout"] as? String == "accordion")
        #expect(succeeded.info["paymentIntentId"] as? String == "int_api_confirmed")
        #expect(succeeded.info["expressCheckout"] == nil)
    }

    // MARK: - Helpers

    private func makeCheckoutSession(
        checkoutToken: String = "checkout-token",
        mode: CheckoutSessionResponse.Mode,
        saveMode: CheckoutSessionResponse.PaymentMethodSave.Mode?,
        nextTriggeredBy: NextTriggerBy?,
        customerId: String? = "cus_checkout",
        includeApplePay: Bool = false
    ) -> Session {
        let applePayOptions = includeApplePay ? ApplePayOptions(merchantIdentifier: "merchant.com.test") : nil
        let session = Session(checkoutToken: checkoutToken, applePayOptions: applePayOptions)
        let paymentMethodSave: CheckoutSessionResponse.PaymentMethodSave? =
            (saveMode != nil || nextTriggeredBy != nil)
            ? CheckoutSessionResponse.PaymentMethodSave(mode: saveMode, nextTriggeredBy: nextTriggeredBy)
            : nil
        let response = CheckoutSessionResponse(
            sellerId: "seller_1",
            mode: mode,
            status: .requested,
            expiresAt: "2026-12-31T23:59:59Z",
            configuration: .init(
                paymentOptions: .init(paymentMethodSave: paymentMethodSave)
            ),
            dataCollection: .init(),
            amount: 50,
            currency: "USD",
            ipCountryCode: "US",
            clientSecret: "pa-secret",
            customerId: customerId
        )
        session.apply(response)
        return session
    }

    private func makeCardProvider(
        mode: CheckoutSessionResponse.Mode,
        saveMode: CheckoutSessionResponse.PaymentMethodSave.Mode?,
        nextTriggeredBy: NextTriggerBy?,
        customerId: String? = "cus_checkout"
    ) -> (CardProvider, MockAPIClient) {
        let session = makeCheckoutSession(
            mode: mode,
            saveMode: saveMode,
            nextTriggeredBy: nextTriggeredBy,
            customerId: customerId
        )
        let apiClient = MockAPIClient()
        apiClient.confirmCheckoutSession.handler = { _ in
            ConfirmCheckoutResponse(
                amount: 50,
                currency: "USD",
                status: .completed,
                paymentStatus: .paid,
                paymentIntent: PaymentIntent(id: "int_card", status: .succeeded)
            )
        }
        let context = PaymentContext(session: session, apiClient: apiClient)
        return (CardProvider(context: context), apiClient)
    }

    private func makeLPMProvider(
        mode: CheckoutSessionResponse.Mode,
        saveMode: CheckoutSessionResponse.PaymentMethodSave.Mode?,
        nextTriggeredBy: NextTriggerBy?,
        customerId: String? = "cus_checkout"
    ) -> (LPMProvider, MockAPIClient) {
        let session = makeCheckoutSession(
            mode: mode,
            saveMode: saveMode,
            nextTriggeredBy: nextTriggeredBy,
            customerId: customerId
        )
        let apiClient = MockAPIClient()
        apiClient.confirmCheckoutSession.handler = { _ in
            ConfirmCheckoutResponse(
                amount: 50,
                currency: "USD",
                status: .completed,
                paymentStatus: .paid,
                paymentIntent: PaymentIntent(id: "int_lpm", status: .succeeded)
            )
        }
        let context = PaymentContext(session: session, apiClient: apiClient)
        return (LPMProvider(context: context), apiClient)
    }

    private func makeSavedConsent(
        id: String,
        methodId: String?,
        nextTriggeredBy: NextTriggerBy
    ) -> PaymentConsent {
        let card = Card(
            expiryMonth: "12",
            expiryYear: "2030",
            cvc: "123",
            last4: "4242",
            brand: "visa",
            numberType: .pan
        )
        let method = PaymentMethod(type: PaymentMethodKeys.card, id: methodId, card: card)
        return PaymentConsent(id: id, paymentMethod: method, nextTriggeredBy: nextTriggeredBy)
    }

    private func encodedBody(of request: ConfirmPaymentRequest) throws -> [String: Any] {
        let data = try JSONEncoder().encode(request)
        return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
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

private final class CheckoutFlowFakeTracker: AnalyticsTracking {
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
