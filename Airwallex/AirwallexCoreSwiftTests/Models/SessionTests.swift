//
//  SessionTests.swift
//  AirwallexCoreSwiftTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexCoreSwift
import Testing

@Suite
struct SessionTests {
    private let paymentIntent: PaymentIntent
    private let customerId = "customer_id"
    private let intentId = "intent_id"
    private let countryCode = "AU"
    private let returnURL = "https://airwallex.com/return"

    init() {
        paymentIntent = PaymentIntent(
            id: "intent_id",
            status: .requiresPaymentMethod,
            amount: 100,
            currency: "AUD",
            customerId: "customer_id",
            clientSecret: "client_secret"
        )
    }

    @Test func initWithDefaultParameters() {
        let session = Session(
            paymentIntent: paymentIntent,
            countryCode: countryCode,
            returnURL: returnURL
        )

        #expect(session.paymentIntent == paymentIntent)
        #expect(session.paymentConsentOptions == nil)
        #expect(session.autoCapture)
        #expect(session.countryCode == countryCode)
        #expect(session.returnURL == returnURL)
        #expect(session.lang == nil)
        #expect(session.billing == nil)
        #expect(session.applePayOptions == nil)
        #expect(session.isCheckoutSession == false)
    }

    @Test func countryCodeDefaultsToCurrentLocale() {
        let session = Session(paymentIntent: paymentIntent)
        #expect(session.countryCode == Session.currentCountryCode)
    }

    @Test func initWithCheckoutResponse() {
        let response = makeCheckoutResponse(
            mode: .payment,
            locale: "zh-Hans",
            amount: Decimal(string: "12.50"),
            currency: "AUD",
            ipCountryCode: "CN",
            clientSecret: "pa-secret",
            customerId: "cus_1",
            uiOptions: CheckoutSessionResponse.UIOptions(submitType: .pay),
            configuration: CheckoutSessionResponse.Configuration(
                paymentMethodOptions: PaymentMethodOptions(autoCapture: false)
            ),
            customer: ContactInfo(
                name: "Jane Doe",
                email: "jane@example.com",
                phoneNumber: "+61 400",
                address: Address(
                    countryCode: "au",
                    state: "NSW",
                    city: "Sydney",
                    street: "1 George St",
                    postcode: "2000"
                )
            )
        )
        let session = makeCheckoutSession(response: response)

        #expect(session.checkoutToken == "checkout-token")
        #expect(session.checkoutSession == response)
        #expect(session.isCheckoutSession)
        #expect(session.paymentIntent == nil)
        #expect(session.paymentIntentProvider == nil)
        #expect(session.paymentConsentOptions == nil)
        #expect(session.transactionMode == TransactionMode.oneOff)
        #expect(session.autoCapture == false)
        #expect(session.countryCode == "AU")
        #expect(session.lang == "zh-Hans")
        #expect(session.currency == "AUD")
        #expect(session.amount == Decimal(string: "12.50"))
        #expect(session.customerId == "cus_1")
        #expect(session.clientSecret == "pa-secret")
        #expect(session.applePayOptions == nil)
        #expect(session.returnURL == nil)
        #expect(session.billing?.firstName == "Jane")
        #expect(session.billing?.lastName == "Doe")
        #expect(session.billing?.email == "jane@example.com")
        #expect(session.billing?.phoneNumber == "+61 400")
        #expect(session.billing?.address?.countryCode == "au")
        #expect(session.billing?.address?.city == "Sydney")
        #expect(session.billing == response.customer)
    }

    @Test func checkoutWithoutContactLeavesBillingNil() {
        let session = makeCheckoutSession(
            response: makeCheckoutResponse(
                customer: ContactInfo(name: "   ", address: Address(countryCode: "", city: ""))
            )
        )
        #expect(session.billing == nil)
    }

    @Test func checkoutCountryUsesShopperCountry() {
        let session = makeCheckoutSession(response: makeCheckoutResponse(ipCountryCode: "CN"))
        #expect(session.countryCode == "CN")
    }

    @Test func checkoutCountryKeepsInitialValueWhenShopperCountryIsMissing() {
        let session = makeCheckoutSession(response: makeCheckoutResponse(ipCountryCode: "XX"))
        #expect(session.countryCode == Session.currentCountryCode)
    }

    @Test func checkoutSubscriptionUsesMerchantTrigger() {
        let response = makeCheckoutResponse(
            mode: .subscription,
            currency: "AUD",
            customerId: "cus_1",
            configuration: CheckoutSessionResponse.Configuration(
                paymentOptions: CheckoutSessionResponse.PaymentOptions(
                    paymentMethodSave: CheckoutSessionResponse.PaymentMethodSave(nextTriggeredBy: .merchant)
                )
            )
        )
        let session = makeCheckoutSession(response: response)
        #expect(session.transactionMode == TransactionMode.recurring)
        #expect(session.paymentConsentOptions?.nextTriggeredBy == .merchant)
    }

    @Test func checkoutPaymentEnabledBecomesRecurring() {
        let response = makeCheckoutResponse(
            mode: .payment,
            currency: "AUD",
            customerId: "cus_1",
            configuration: CheckoutSessionResponse.Configuration(
                paymentOptions: CheckoutSessionResponse.PaymentOptions(
                    paymentMethodSave: CheckoutSessionResponse.PaymentMethodSave(
                        mode: .enabled,
                        nextTriggeredBy: .merchant
                    )
                )
            )
        )
        let session = makeCheckoutSession(response: response)
        #expect(session.transactionMode == TransactionMode.recurring)
        #expect(session.paymentConsentOptions?.nextTriggeredBy == .merchant)
    }

    @Test func checkoutSetupDefaultsToCustomerTrigger() {
        let session = makeCheckoutSession(response: makeCheckoutResponse(mode: .setup, customerId: "cus_1"))
        #expect(session.transactionMode == TransactionMode.recurring)
        #expect(session.paymentConsentOptions?.nextTriggeredBy == .customer)
    }

    @Test func checkoutReturnURLUsesResponse() {
        let session = makeCheckoutSession(
            response: makeCheckoutResponse(returnURL: URL(string: "https://checkout.example/return"))
        )
        #expect(session.returnURL == "https://checkout.example/return")
    }

    @Test func decodePaymentConsentList() throws {
        let data = Data("""
        {
          \(requiredCheckoutJSON),
          "configuration": {},
          "clientSecret": "pa-secret",
          "paymentConsentList": [{
            "id": "cst_1",
            "status": "VERIFIED",
            "nextTriggeredBy": "customer",
            "paymentMethod": {
              "type": "card",
              "id": "mtd_1",
              "card": {
                "bin": "411111",
                "brand": "visa",
                "last4": "1111",
                "numberType": "PAN",
                "expiryMonth": "12",
                "expiryYear": "2030",
                "name": "Jane Doe"
              },
              "applepay": {}
            }
          }]
        }
        """.utf8)
        let response = try JSONDecoder().decode(CheckoutSessionResponse.self, from: data)
        #expect(response.clientSecret == "pa-secret")
        #expect(response.paymentConsentList?.first?.id == "cst_1")
        #expect(response.paymentConsentList?.first?.status == .verified)
        let method = response.paymentConsentList?.first?.paymentMethod
        #expect(method?.type == "card")
        #expect(method?.id == "mtd_1")
        #expect(method?.card?.bin == "411111")
        #expect(method?.card?.brand == "visa")
        #expect(method?.card?.last4 == "1111")
        #expect(method?.card?.numberType == "PAN")
        #expect(method?.card?.expiryMonth == "12")
        #expect(method?.card?.expiryYear == "2030")
        #expect(method?.card?.name == "Jane Doe")
    }

    @Test func decodeUIOptionsSubmitTypeAndLayout() throws {
        let data = Data("""
        {
          \(requiredCheckoutJSON),
          "configuration": {},
          "uiOptions": {
            "layout": {
              "paymentMethods": "accordion"
            },
            "submitType": "pay"
          }
        }
        """.utf8)
        let response = try JSONDecoder().decode(CheckoutSessionResponse.self, from: data)
        #expect(response.uiOptions?.submitType == .pay)
        #expect(response.uiOptions?.layout?.paymentMethods == .accordion)
    }

    @Test func decodeUnrecognizedEnumsKeepsRawValues() throws {
        let data = Data("""
        {
          "sellerId": "seller",
          "uiMode": "HOSTED",
          "mode": "AWX_ACCOUNT_PAYMENT",
          "type": "PAYMENT",
          "status": "PAUSED",
          "expiresAt": "2026-10-26T00:00:00Z",
          "dataCollection": {
            "billingAddress": false,
            "name": false,
            "email": false,
            "phoneNumber": false,
            "taxId": false
          },
          "configuration": {
            "paymentOptions": {
              "authorizationType": "INCREMENTAL",
              "paymentMethodSave": { "mode": "MERCHANT_ONLY", "nextTriggeredBy": "customer" }
            }
          },
          "uiOptions": {
            "layout": { "paymentMethods": "list" },
            "submitType": "donate"
          }
        }
        """.utf8)
        let response = try JSONDecoder().decode(CheckoutSessionResponse.self, from: data)
        #expect(response.mode == .unknown("AWX_ACCOUNT_PAYMENT"))
        #expect(response.type == .payment)
        #expect(response.status == .unknown("PAUSED"))
        #expect(response.uiOptions?.submitType == .unknown("donate"))
        #expect(response.uiOptions?.layout?.paymentMethods == .unknown("list"))
        #expect(response.configuration.paymentOptions?.authorizationType == "INCREMENTAL")
        #expect(response.configuration.paymentOptions?.paymentMethodSave?.mode == .unknown("MERCHANT_ONLY"))
        #expect(response.paymentConsentOptions == nil)
    }

    @Test func decodePaymentOptions() throws {
        let data = Data("""
        {
          \(requiredCheckoutJSON),
          "configuration": {
            "paymentOptions": {
              "authorizationType": "PRE_AUTH",
              "supportedCardNetworks": ["visa", "mastercard"],
              "paymentMethodSave": { "mode": "COLLECT_CONSENT", "nextTriggeredBy": "customer" }
            }
          }
        }
        """.utf8)
        let response = try JSONDecoder().decode(CheckoutSessionResponse.self, from: data)
        let paymentOptions = response.configuration.paymentOptions
        #expect(paymentOptions?.authorizationType == "PRE_AUTH")
        #expect(paymentOptions?.supportedCardNetworks == ["visa", "mastercard"])
        #expect(paymentOptions?.paymentMethodSave?.mode == .collectConsent)
        #expect(paymentOptions?.paymentMethodSave?.nextTriggeredBy == .customer)
    }

    @Test func initWithCustomParameters() {
        let consentOptions = PaymentConsentOptions(nextTriggeredBy: .merchant, merchantTriggerReason: .scheduled)
        let applePayOptions = ApplePayOptions(merchantIdentifier: "merchant.com.test")
        let billing = ContactInfo(
            firstName: "Jane",
            lastName: "Doe",
            email: "jane@example.com",
            phoneNumber: "+61 400",
            address: Address(countryCode: "AU", city: "Sydney")
        )

        let session = Session(
            paymentIntent: paymentIntent,
            countryCode: countryCode,
            applePayOptions: applePayOptions,
            autoCapture: false,
            billing: billing,
            lang: "zh-Hans",
            paymentConsentOptions: consentOptions,
            returnURL: returnURL
        )

        #expect(session.paymentIntent == paymentIntent)
        #expect(session.paymentConsentOptions?.nextTriggeredBy == consentOptions.nextTriggeredBy)
        #expect(session.paymentConsentOptions?.merchantTriggerReason == consentOptions.merchantTriggerReason)
        #expect(session.autoCapture == false)
        #expect(session.countryCode == countryCode)
        #expect(session.returnURL == returnURL)
        #expect(session.lang == "zh-Hans")
        #expect(session.billing == billing)
        #expect(session.applePayOptions?.merchantIdentifier == applePayOptions.merchantIdentifier)
    }

    @Test func initWithPaymentIntentProviderDefaultParameters() {
        let provider = MockPaymentIntentProvider(
            customerId: customerId,
            currency: "AUD",
            amount: NSDecimalNumber(value: 100)
        )

        let session = Session(
            paymentIntentProvider: provider,
            countryCode: countryCode,
            returnURL: returnURL
        )

        #expect(session.paymentIntent == nil)
        #expect(session.paymentIntentProvider != nil)
        #expect(session.paymentConsentOptions == nil)
        #expect(session.autoCapture)
        #expect(session.countryCode == countryCode)
        #expect(session.returnURL == returnURL)
        #expect(session.lang == nil)
        #expect(session.billing == nil)
        #expect(session.applePayOptions == nil)
    }

    @Test func initWithPaymentIntentProviderCustomParameters() {
        let provider = MockPaymentIntentProvider(
            customerId: customerId,
            currency: "AUD",
            amount: NSDecimalNumber(value: 100)
        )

        let consentOptions = PaymentConsentOptions(nextTriggeredBy: .merchant, merchantTriggerReason: .scheduled)
        let applePayOptions = ApplePayOptions(merchantIdentifier: "merchant.com.test")
        let billing = ContactInfo(
            firstName: "Jane",
            lastName: "Doe",
            email: "jane@example.com",
            phoneNumber: "+61 400",
            address: Address(countryCode: "AU", city: "Sydney")
        )

        let session = Session(
            paymentIntentProvider: provider,
            countryCode: countryCode,
            applePayOptions: applePayOptions,
            autoCapture: false,
            billing: billing,
            lang: "zh-Hans",
            paymentConsentOptions: consentOptions,
            returnURL: returnURL
        )

        #expect(session.paymentIntent == nil)
        #expect(session.paymentIntentProvider != nil)
        #expect(session.paymentConsentOptions?.nextTriggeredBy == consentOptions.nextTriggeredBy)
        #expect(session.paymentConsentOptions?.merchantTriggerReason == consentOptions.merchantTriggerReason)
        #expect(session.autoCapture == false)
        #expect(session.countryCode == countryCode)
        #expect(session.returnURL == returnURL)
        #expect(session.lang == "zh-Hans")
        #expect(session.billing == billing)
        #expect(session.applePayOptions?.merchantIdentifier == applePayOptions.merchantIdentifier)
    }

    @Test func customerIdComesFromPaymentIntent() {
        let session = Session(
            paymentIntent: paymentIntent,
            countryCode: countryCode,
            returnURL: returnURL
        )

        #expect(session.customerId == customerId)

        let withoutCustomer = PaymentIntent(
            id: paymentIntent.id,
            status: paymentIntent.status,
            amount: paymentIntent.amount,
            currency: paymentIntent.currency,
            clientSecret: paymentIntent.clientSecret
        )
        let sessionWithoutCustomer = Session(
            paymentIntent: withoutCustomer,
            countryCode: countryCode,
            returnURL: returnURL
        )
        #expect(sessionWithoutCustomer.customerId == nil)
    }

    @Test func currency() {
        let session = Session(
            paymentIntent: paymentIntent,
            countryCode: countryCode,
            returnURL: returnURL
        )

        #expect(session.currency == "AUD")
    }

    @Test func amount() {
        let session = Session(
            paymentIntent: paymentIntent,
            countryCode: countryCode,
            returnURL: returnURL
        )

        #expect(session.amount == paymentIntent.amount)
    }

    @Test func paymentIntentId() {
        let session = Session(
            paymentIntent: paymentIntent,
            countryCode: countryCode,
            returnURL: returnURL
        )

        #expect(session.paymentIntentId == intentId)
    }

    @Test func transactionModeOneOff() {
        let session = Session(
            paymentIntent: paymentIntent,
            countryCode: countryCode,
            returnURL: returnURL
        )

        #expect(session.transactionMode == TransactionMode.oneOff)
    }

    @Test func transactionModeRecurring() {
        let consentOptions = PaymentConsentOptions(nextTriggeredBy: .merchant)
        let session = Session(
            paymentIntent: paymentIntent,
            countryCode: countryCode,
            paymentConsentOptions: consentOptions,
            returnURL: returnURL
        )

        #expect(session.transactionMode == TransactionMode.recurring)
    }

    @Test func customerIdWithProvider() {
        let provider = MockPaymentIntentProvider(
            customerId: customerId,
            currency: "AUD",
            amount: NSDecimalNumber(value: 100)
        )

        let session = Session(
            paymentIntentProvider: provider,
            countryCode: countryCode,
            returnURL: returnURL
        )

        #expect(session.customerId == customerId)

        let providerWithoutCustomer = MockPaymentIntentProvider(
            customerId: nil,
            currency: "AUD",
            amount: NSDecimalNumber(value: 100)
        )

        let sessionWithoutCustomer = Session(
            paymentIntentProvider: providerWithoutCustomer,
            countryCode: countryCode,
            returnURL: returnURL
        )

        #expect(sessionWithoutCustomer.customerId == nil)
    }

    @Test func currencyWithProvider() {
        let provider = MockPaymentIntentProvider(
            customerId: customerId,
            currency: "USD",
            amount: NSDecimalNumber(value: 100)
        )

        let session = Session(
            paymentIntentProvider: provider,
            countryCode: countryCode,
            returnURL: returnURL
        )

        #expect(session.currency == "USD")
    }

    @Test func paymentIntentIdWithProvider() {
        let provider = MockPaymentIntentProvider(
            customerId: customerId,
            currency: "AUD",
            amount: NSDecimalNumber(value: 100)
        )

        let session = Session(
            paymentIntentProvider: provider,
            countryCode: countryCode,
            returnURL: returnURL
        )

        #expect(session.paymentIntentId == nil)
    }

    @Test func paymentIntentIdWithCheckoutSession() {
        let session = Session(checkoutToken: "checkout-token")
        #expect(session.paymentIntentId == nil)

        var response = makeCheckoutResponse()
        session.apply(response)
        #expect(session.paymentIntentId == nil)

        response = CheckoutSessionResponse(
            sellerId: "seller",
            uiMode: "HOSTED",
            mode: .payment,
            status: .requested,
            expiresAt: "2026-10-26T00:00:00Z",
            configuration: .init(),
            dataCollection: .init(),
            paymentIntent: .init(id: "int_from_checkout", status: .succeeded)
        )
        session.apply(response)
        #expect(session.paymentIntentId == "int_from_checkout")
    }

    @Test func transactionModeWithProviderOneOff() {
        let provider = MockPaymentIntentProvider(
            customerId: customerId,
            currency: "AUD",
            amount: NSDecimalNumber(value: 100)
        )

        let session = Session(
            paymentIntentProvider: provider,
            countryCode: countryCode,
            returnURL: returnURL
        )

        #expect(session.transactionMode == TransactionMode.oneOff)
    }

    @Test func transactionModeWithProviderRecurring() {
        let provider = MockPaymentIntentProvider(
            customerId: customerId,
            currency: "AUD",
            amount: NSDecimalNumber(value: 100)
        )

        let consentOptions = PaymentConsentOptions(nextTriggeredBy: .merchant)
        let session = Session(
            paymentIntentProvider: provider,
            countryCode: countryCode,
            paymentConsentOptions: consentOptions,
            returnURL: returnURL
        )

        #expect(session.transactionMode == TransactionMode.recurring)
    }

    private func makeCheckoutResponse(
        mode: CheckoutSessionResponse.Mode = .payment,
        status: CheckoutSessionResponse.Status = .requested,
        locale: String? = nil,
        amount: Decimal? = nil,
        currency: String? = nil,
        ipCountryCode: String? = nil,
        clientSecret: String? = nil,
        customerId: String? = nil,
        uiOptions: CheckoutSessionResponse.UIOptions? = nil,
        configuration: CheckoutSessionResponse.Configuration = .init(),
        customer: ContactInfo? = nil,
        returnURL: URL? = nil
    ) -> CheckoutSessionResponse {
        CheckoutSessionResponse(
            sellerId: "seller",
            uiMode: "HOSTED",
            mode: mode,
            status: status,
            expiresAt: "2026-10-26T00:00:00Z",
            configuration: configuration,
            dataCollection: .init(
                billingAddress: false,
                name: false,
                email: false,
                phoneNumber: false,
                taxId: false
            ),
            locale: locale,
            amount: amount,
            currency: currency,
            ipCountryCode: ipCountryCode,
            clientSecret: clientSecret,
            customerId: customerId,
            uiOptions: uiOptions,
            customer: customer,
            returnURL: returnURL
        )
    }

    private func makeCheckoutSession(
        checkoutToken: String = "checkout-token",
        response: CheckoutSessionResponse
    ) -> Session {
        let session = Session(checkoutToken: checkoutToken)
        session.apply(response)
        return session
    }
}

private let requiredCheckoutJSON = """
"sellerId": "seller", "uiMode": "HOSTED", "mode": "PAYMENT", "type": "PAYMENT", "status": "REQUESTED", \
"expiresAt": "2026-10-26T00:00:00Z", \
"dataCollection": {"billingAddress": false, "name": false, "email": false, "phoneNumber": false, "taxId": false}
"""
