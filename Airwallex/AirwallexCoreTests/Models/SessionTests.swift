//
//  SessionTests.swift
//  AirwallexCoreTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCore
import Foundation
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
                paymentOptions: CheckoutSessionResponse.PaymentOptions(autoCapture: false)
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
        #expect(session.billing?.address?.countryCode == "AU")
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
        let session = makeCheckoutSession(response: makeCheckoutResponse(ipCountryCode: " cn "))
        #expect(session.countryCode == "CN")
    }

    @Test func checkoutCountryFallsBackToIPCountryWhenCustomerCountryIsInvalid() {
        let session = makeCheckoutSession(
            response: makeCheckoutResponse(
                ipCountryCode: "sg",
                customer: ContactInfo(address: Address(countryCode: "ZZ", city: "Unknown"))
            )
        )
        #expect(session.countryCode == "SG")
        #expect(session.billing?.address?.countryCode == nil)
    }

    @Test func checkoutCountryKeepsInitialValueWhenShopperCountryIsMissing() {
        let session = makeCheckoutSession(response: makeCheckoutResponse(ipCountryCode: "XX"))
        #expect(session.countryCode == Session.currentCountryCode)
    }

    @Test func checkoutApplyPreservesClientSecretWhenRefreshedResponseOmitsIt() {
        let session = Session(checkoutToken: "checkout-token")
        let initial = makeCheckoutResponse(ipCountryCode: "AU", clientSecret: "pa-secret")
        session.apply(initial)
        #expect(session.clientSecret == "pa-secret")
        #expect(session.countryCode == "AU")

        let refreshedWithoutSecret = makeCheckoutResponse(ipCountryCode: nil, clientSecret: nil)
        session.apply(refreshedWithoutSecret)
        #expect(session.clientSecret == "pa-secret")
        #expect(session.countryCode == "AU")

        let refreshedWithBlankSecret = makeCheckoutResponse(ipCountryCode: nil, clientSecret: "")
        session.apply(refreshedWithBlankSecret)
        #expect(session.clientSecret == "pa-secret")

        let refreshedWithNewSecret = makeCheckoutResponse(ipCountryCode: "SG", clientSecret: "pa-secret-2")
        session.apply(refreshedWithNewSecret)
        #expect(session.clientSecret == "pa-secret-2")
        #expect(session.countryCode == "SG")
    }

    @Test func checkoutSubscriptionHasNoConsentOptions() {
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
        #expect(session.transactionMode == TransactionMode.oneOff)
        #expect(session.paymentConsentOptions == nil)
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
        #expect(session.paymentConsentOptions?.isOmittable == true)
    }

    @Test func checkoutSetupDefaultsToMerchantTrigger() {
        let session = makeCheckoutSession(response: makeCheckoutResponse(mode: .setup, customerId: "cus_1"))
        #expect(session.transactionMode == TransactionMode.recurring)
        #expect(session.paymentConsentOptions?.nextTriggeredBy == .merchant)
        #expect(session.paymentConsentOptions?.isOmittable == true)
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
        #expect(method?.card?.brand == "visa")
        #expect(method?.card?.last4 == "1111")
        #expect(method?.card?.numberType == .pan)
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
              "type": "accordion"
            },
            "submitType": "pay"
          }
        }
        """.utf8)
        let response = try JSONDecoder().decode(CheckoutSessionResponse.self, from: data)
        #expect(response.uiOptions?.submitType == .pay)
        #expect(response.uiOptions?.layout?.type == .accordion)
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
            "layout": { "type": "list" },
            "submitType": "donate"
          }
        }
        """.utf8)
        let response = try JSONDecoder().decode(CheckoutSessionResponse.self, from: data)
        #expect(response.mode == .unknown("AWX_ACCOUNT_PAYMENT"))
        #expect(response.type == .payment)
        #expect(response.status == .unknown("PAUSED"))
        #expect(response.uiOptions?.submitType == SubmitType(rawValue: "donate"))
        #expect(response.uiOptions?.layout?.type == .unknown("list"))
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
              "autoCapture": false,
              "authorizationType": "PRE_AUTH",
              "allowedCardNetworks": ["visa", "mastercard"],
              "paymentMethodSave": { "mode": "COLLECT_CONSENT", "nextTriggeredBy": "customer" }
            }
          }
        }
        """.utf8)
        let response = try JSONDecoder().decode(CheckoutSessionResponse.self, from: data)
        let paymentOptions = response.configuration.paymentOptions
        #expect(paymentOptions?.autoCapture == false)
        #expect(paymentOptions?.authorizationType == "PRE_AUTH")
        #expect(paymentOptions?.allowedCardNetworks == [.visa, .mastercard])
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
        let provider = PaymentIntentProvider.mock(
            customerId: customerId,
            currency: "AUD",
            amount: 100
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
        let provider = PaymentIntentProvider.mock(
            customerId: customerId,
            currency: "AUD",
            amount: 100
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
        let provider = PaymentIntentProvider.mock(
            customerId: customerId,
            currency: "AUD",
            amount: 100
        )

        let session = Session(
            paymentIntentProvider: provider,
            countryCode: countryCode,
            returnURL: returnURL
        )

        #expect(session.customerId == customerId)

        let providerWithoutCustomer = PaymentIntentProvider.mock(
            customerId: nil,
            currency: "AUD",
            amount: 100
        )

        let sessionWithoutCustomer = Session(
            paymentIntentProvider: providerWithoutCustomer,
            countryCode: countryCode,
            returnURL: returnURL
        )

        #expect(sessionWithoutCustomer.customerId == nil)
    }

    @Test func currencyWithProvider() {
        let provider = PaymentIntentProvider.mock(
            customerId: customerId,
            currency: "USD",
            amount: 100
        )

        let session = Session(
            paymentIntentProvider: provider,
            countryCode: countryCode,
            returnURL: returnURL
        )

        #expect(session.currency == "USD")
    }

    @Test func paymentIntentIdWithProvider() {
        let provider = PaymentIntentProvider.mock(
            customerId: customerId,
            currency: "AUD",
            amount: 100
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
        let provider = PaymentIntentProvider.mock(
            customerId: customerId,
            currency: "AUD",
            amount: 100
        )

        let session = Session(
            paymentIntentProvider: provider,
            countryCode: countryCode,
            returnURL: returnURL
        )

        #expect(session.transactionMode == TransactionMode.oneOff)
    }

    @Test func transactionModeWithProviderRecurring() {
        let provider = PaymentIntentProvider.mock(
            customerId: customerId,
            currency: "AUD",
            amount: 100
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

    @Test func cardSavePolicyForLegacySessions() {
        let oneOffWithCustomer = Session(paymentIntent: paymentIntent, countryCode: countryCode)
        #expect(oneOffWithCustomer.cardSavePolicy == .collectConsent(nextTriggeredBy: .customer))
        #expect(
            oneOffWithCustomer.resolvedCardSchemes(
                fallback: [.visa, CardBrand(rawValue: "unknown"), .mastercard, .visa]
            ) == [.visa, .mastercard, .maestro]
        )
        #expect(oneOffWithCustomer.resolvedCardSchemes(fallback: [.visa, .amex]) == [.visa, .amex])
        #expect(oneOffWithCustomer.resolvedCardSchemes(fallback: nil).isEmpty)

        let guestIntent = PaymentIntent(
            id: "int_guest",
            status: .requiresPaymentMethod,
            amount: 100,
            currency: "AUD",
            customerId: nil,
            clientSecret: "secret"
        )
        let guestOneOff = Session(paymentIntent: guestIntent, countryCode: countryCode)
        #expect(guestOneOff.cardSavePolicy == .disabled)

        let recurring = Session(
            paymentIntent: paymentIntent,
            countryCode: countryCode,
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .merchant)
        )
        #expect(recurring.cardSavePolicy == .automatic(nextTriggeredBy: .merchant))
    }

    @Test func cardSavePolicyAndSupportedSchemesForCheckoutSessions() {
        let unloaded = Session(checkoutToken: "checkout-token")
        #expect(unloaded.cardSavePolicy == .disabled)
        #expect(unloaded.resolvedCardSchemes(fallback: [.visa]).isEmpty)

        let guest = makeCheckoutSession(
            response: makeCheckoutResponse(
                mode: .payment,
                customerId: nil,
                configuration: .init(
                    paymentOptions: .init(
                        allowedCardNetworks: [.visa, .mastercard],
                        paymentMethodSave: .init(mode: .collectConsent, nextTriggeredBy: .merchant)
                    )
                )
            )
        )
        #expect(guest.cardSavePolicy == .disabled)
        #expect(guest.resolvedCardSchemes(fallback: [.amex]) == [.visa, .mastercard, .maestro])

        let collectMerchant = makeCheckoutSession(
            response: makeCheckoutResponse(
                mode: .payment,
                customerId: "cus_1",
                configuration: .init(
                    paymentOptions: .init(
                        paymentMethodSave: .init(mode: .collectConsent, nextTriggeredBy: .merchant)
                    )
                )
            )
        )
        #expect(collectMerchant.cardSavePolicy == .collectConsent(nextTriggeredBy: .merchant))

        let collectDefault = makeCheckoutSession(
            response: makeCheckoutResponse(mode: .payment, customerId: "cus_1")
        )
        #expect(collectDefault.cardSavePolicy == .collectConsent(nextTriggeredBy: .customer))

        let enabledMerchant = makeCheckoutSession(
            response: makeCheckoutResponse(
                mode: .payment,
                customerId: "cus_1",
                configuration: .init(
                    paymentOptions: .init(
                        paymentMethodSave: .init(mode: .enabled, nextTriggeredBy: .merchant)
                    )
                )
            )
        )
        #expect(enabledMerchant.cardSavePolicy == .automatic(nextTriggeredBy: .merchant))

        let enabledOmitted = makeCheckoutSession(
            response: makeCheckoutResponse(
                mode: .payment,
                customerId: "cus_1",
                configuration: .init(
                    paymentOptions: .init(
                        paymentMethodSave: .init(mode: .enabled, nextTriggeredBy: nil)
                    )
                )
            )
        )
        #expect(enabledOmitted.cardSavePolicy == .automatic(nextTriggeredBy: .customer))

        let disabled = makeCheckoutSession(
            response: makeCheckoutResponse(
                mode: .payment,
                customerId: "cus_1",
                configuration: .init(
                    paymentOptions: .init(
                        paymentMethodSave: .init(mode: .disabled, nextTriggeredBy: .merchant)
                    )
                )
            )
        )
        #expect(disabled.cardSavePolicy == .disabled)

        let setupMerchant = makeCheckoutSession(
            response: makeCheckoutResponse(
                mode: .setup,
                customerId: "cus_1",
                configuration: .init(
                    paymentOptions: .init(
                        paymentMethodSave: .init(mode: nil, nextTriggeredBy: .merchant)
                    )
                )
            )
        )
        #expect(setupMerchant.cardSavePolicy == .automatic(nextTriggeredBy: .merchant))

        let setupOmitted = makeCheckoutSession(
            response: makeCheckoutResponse(mode: .setup, customerId: "cus_1")
        )
        #expect(setupOmitted.cardSavePolicy == .automatic(nextTriggeredBy: .merchant))

        let setupCustomer = makeCheckoutSession(
            response: makeCheckoutResponse(
                mode: .setup,
                customerId: "cus_1",
                configuration: .init(
                    paymentOptions: .init(
                        paymentMethodSave: .init(mode: nil, nextTriggeredBy: .customer)
                    )
                )
            )
        )
        #expect(setupCustomer.cardSavePolicy == .automatic(nextTriggeredBy: .customer))
    }

    @Test func businessNameResolvesWithFallbackOrder() {
        let jwtWithBusinessName = makeJWT(payload: ["business_name": "  JWT Business  "])
        let jwtWithBlankBusinessName = makeJWT(payload: ["business_name": "   "])
        let checkoutTokenWithBusinessName = makeJWT(payload: ["business_name": "  Token Business  "])

        // Checkout Session: paymentIntentData.descriptor → legalEntity?.name → business_name in JWT → ""
        let checkoutWithDescriptor = makeCheckoutSession(
            response: makeCheckoutResponse(
                clientSecret: jwtWithBusinessName,
                legalEntity: .init(name: "Legal Entity Name"),
                paymentIntentData: .init(descriptor: "  Demo Store  ")
            )
        )
        #expect(checkoutWithDescriptor.businessName == "Demo Store")

        let checkoutFallbackToLegalEntity = makeCheckoutSession(
            response: makeCheckoutResponse(
                clientSecret: jwtWithBusinessName,
                legalEntity: .init(name: "  Legal Entity Name  "),
                paymentIntentData: .init(descriptor: "   ")
            )
        )
        #expect(checkoutFallbackToLegalEntity.businessName == "Legal Entity Name")

        let checkoutOnlyLegalEntity = makeCheckoutSession(
            response: makeCheckoutResponse(
                clientSecret: jwtWithBusinessName,
                legalEntity: .init(name: "Legal Entity Name")
            )
        )
        #expect(checkoutOnlyLegalEntity.businessName == "Legal Entity Name")

        let checkoutFallbackToClientSecretJWT = makeCheckoutSession(
            response: makeCheckoutResponse(
                clientSecret: jwtWithBusinessName,
                legalEntity: .init(name: "  "),
                paymentIntentData: .init(descriptor: "   ")
            )
        )
        #expect(checkoutFallbackToClientSecretJWT.businessName == "JWT Business")

        let checkoutDoesNotDecodeCheckoutToken = makeCheckoutSession(
            checkoutToken: checkoutTokenWithBusinessName,
            response: makeCheckoutResponse(
                clientSecret: jwtWithBlankBusinessName,
                legalEntity: .init(name: "  "),
                paymentIntentData: .init(descriptor: "   ")
            )
        )
        #expect(checkoutDoesNotDecodeCheckoutToken.businessName == "")

        let checkoutBlank = makeCheckoutSession(
            response: makeCheckoutResponse(
                clientSecret: jwtWithBlankBusinessName,
                legalEntity: .init(name: "  "),
                paymentIntentData: .init(descriptor: "   ")
            )
        )
        #expect(checkoutBlank.businessName == "")

        let checkoutOmitted = makeCheckoutSession(response: makeCheckoutResponse())
        #expect(checkoutOmitted.businessName == "")

        // Payment Intent flow: paymentIntent.descriptor → business_name in JWT → ""
        let intentWithDescriptor = Session(
            paymentIntent: PaymentIntent(
                id: "int_1",
                status: .requiresPaymentMethod,
                amount: 10,
                currency: "AUD",
                clientSecret: jwtWithBusinessName,
                descriptor: "  Intent Merchant  "
            )
        )
        #expect(intentWithDescriptor.businessName == "Intent Merchant")

        let intentFallbackToJWT = Session(
            paymentIntent: PaymentIntent(
                id: "int_1",
                status: .requiresPaymentMethod,
                amount: 10,
                currency: "AUD",
                clientSecret: jwtWithBusinessName,
                descriptor: " "
            )
        )
        #expect(intentFallbackToJWT.businessName == "JWT Business")

        let intentNilDescriptorUsesJWT = Session(
            paymentIntent: PaymentIntent(
                id: "int_1",
                status: .requiresPaymentMethod,
                amount: 10,
                currency: "AUD",
                clientSecret: jwtWithBusinessName
            )
        )
        #expect(intentNilDescriptorUsesJWT.businessName == "JWT Business")

        let intentBlank = Session(
            paymentIntent: PaymentIntent(
                id: "int_1",
                status: .requiresPaymentMethod,
                amount: 10,
                currency: "AUD",
                clientSecret: jwtWithBlankBusinessName,
                descriptor: " "
            )
        )
        #expect(intentBlank.businessName == "")

        let intentNil = Session(
            paymentIntent: PaymentIntent(id: "int_1", status: .requiresPaymentMethod, amount: 10, currency: "AUD")
        )
        #expect(intentNil.businessName == "")
    }

    @Test func checkoutSessionIdDecodesResourceIdFromCheckoutToken() throws {
        let standardToken = makeJWT(payload: ["resource_id": "seller_123:bco_456"])
        #expect(Session(checkoutToken: standardToken).checkoutSessionId == "bco_456")

        // Ensure unpadded Base64URL payload containing '-' and '_' decodes cleanly.
        let rawPayload = Data(#"{"resource_id":"seller_123:bco_url_safe","pad":"?>?>?>"}"#.utf8)
        let payloadSegment = rawPayload
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        let urlSafeToken = "eyJhbGciOiJIUzI1NiJ9.\(payloadSegment).signature"
        #expect(payloadSegment.contains("-"))
        #expect(payloadSegment.contains("_"))
        #expect(!payloadSegment.contains("="))
        #expect(payloadSegment.count % 4 == 3)
        #expect(Session(checkoutToken: urlSafeToken).checkoutSessionId == "bco_url_safe")

        let multipleColons = makeJWT(payload: ["resource_id": "org_1:seller_123:bco_789"])
        #expect(Session(checkoutToken: multipleColons).checkoutSessionId == "bco_789")

        let noColon = makeJWT(payload: ["resource_id": "bco_only"])
        #expect(Session(checkoutToken: noColon).checkoutSessionId == "bco_only")

        let trailingColon = makeJWT(payload: ["resource_id": "seller_123:"])
        #expect(Session(checkoutToken: trailingColon).checkoutSessionId == nil)

        let blankAfterColon = makeJWT(payload: ["resource_id": "seller_123:   "])
        #expect(Session(checkoutToken: blankAfterColon).checkoutSessionId == nil)

        let missingClaim = makeJWT(payload: ["org_id": "org_1"])
        #expect(Session(checkoutToken: missingClaim).checkoutSessionId == nil)

        let nonStringClaim = makeJWT(payload: ["resource_id": 12345])
        #expect(Session(checkoutToken: nonStringClaim).checkoutSessionId == nil)

        #expect(Session(checkoutToken: "not-a-jwt").checkoutSessionId == nil)
        #expect(Session(checkoutToken: "").checkoutSessionId == nil)

        let intentSession = Session(
            paymentIntent: PaymentIntent(id: "int_1", status: .requiresPaymentMethod, amount: 10, currency: "AUD")
        )
        #expect(intentSession.checkoutSessionId == nil)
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
        legalEntity: CheckoutSessionResponse.LegalEntity? = nil,
        paymentIntentData: CheckoutSessionResponse.PaymentIntentData? = nil,
        returnURL: URL? = nil
    ) -> CheckoutSessionResponse {
        CheckoutSessionResponse(
            sellerId: "seller",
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
            legalEntity: legalEntity,
            paymentIntentData: paymentIntentData,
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
