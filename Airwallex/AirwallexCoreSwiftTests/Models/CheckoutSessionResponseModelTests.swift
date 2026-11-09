//
//  CheckoutSessionResponseModelTests.swift
//  AirwallexCoreSwiftTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexCoreSwift
import Testing

@Suite
struct CheckoutSessionResponseModelTests {
    @Test func decodesConfirmCheckoutResponse() throws {
        let data = Data("""
        {
          "amount": 50.0,
          "currency": "USD",
          "paymentConsent": null,
          "paymentIntent": {
            "baseAmount": 50.0,
            "customerId": null,
            "id": "int_sgstp594mhnvjkrlkk6",
            "latestPaymentAttempt": {
              "id": "att_sgst5js4mhnvjkrp6ea_krlkk6",
              "status": "AUTHORIZED"
            },
            "nextAction": null,
            "status": "SUCCEEDED"
          },
          "paymentStatus": "PAID",
          "status": "COMPLETED"
        }
        """.utf8)
        let response = try JSONDecoder().decode(ConfirmCheckoutResponse.self, from: data)
        #expect(response.amount == Decimal(string: "50.0"))
        #expect(response.currency == "USD")
        #expect(response.status == .completed)
        #expect(response.paymentStatus == .paid)
        let unknown = try JSONDecoder().decode(
            ConfirmCheckoutResponse.self,
            from: Data(#"{"amount":1,"currency":"USD","status":"COMPLETED","paymentStatus":"PARTIALLY_PAID"}"#.utf8)
        )
        #expect(unknown.paymentStatus == .unknown("PARTIALLY_PAID"))
        #expect(response.paymentConsent == nil)
        #expect(response.paymentIntent?.id == "int_sgstp594mhnvjkrlkk6")
        #expect(response.paymentIntent?.status == "SUCCEEDED")
        #expect(response.paymentIntent?.baseAmount == Decimal(string: "50.0"))
        #expect(response.paymentIntent?.nextAction == nil)
        #expect(response.nextAction == nil)
        #expect(response.consentId == nil)
    }

    @Test func decodesSavedPaymentConsent() throws {
        let data = Data("""
        {
          "id": "cst_sgsttckrfhnw945oj64",
          "nextTriggeredBy": "customer",
          "paymentMethod": {
            "card": {
              "bin": "41111111",
              "brand": "visa",
              "cardType": "DEBIT",
              "expiryMonth": "03",
              "expiryYear": "2033",
              "fingerprint": "qwPGaVtAJ85dRyfAjRS8+PZuPZs=",
              "issuerCountryCode": "NL",
              "last4": "1111",
              "name": "",
              "numberType": "PAN"
            },
            "id": "mtd_sgsttckrfhnw945ofb7",
            "type": "card"
          },
          "status": "VERIFIED"
        }
        """.utf8)
        let consent = try JSONDecoder().decode(PaymentConsent.self, from: data)
        #expect(consent.id == "cst_sgsttckrfhnw945oj64")
        #expect(consent.status == .verified)
        #expect(consent.nextTriggeredBy == .customer)
        let unknown = try JSONDecoder().decode(
            PaymentConsent.self,
            from: Data(#"{"id":"cst_unknown","nextTriggeredBy":"platform","status":"SUSPENDED"}"#.utf8)
        )
        #expect(unknown.nextTriggeredBy == .unknown("platform"))
        #expect(unknown.status == .unknown("SUSPENDED"))
        #expect(consent.paymentMethod?.id == "mtd_sgsttckrfhnw945ofb7")
        #expect(consent.paymentMethod?.type == "card")
        #expect(consent.paymentMethod?.card?.bin == "41111111")
        #expect(consent.paymentMethod?.card?.brand == "visa")
        #expect(consent.paymentMethod?.card?.cardType == "DEBIT")
        #expect(consent.paymentMethod?.card?.expiryMonth == "03")
        #expect(consent.paymentMethod?.card?.expiryYear == "2033")
        #expect(consent.paymentMethod?.card?.fingerprint == "qwPGaVtAJ85dRyfAjRS8+PZuPZs=")
        #expect(consent.paymentMethod?.card?.issuerCountryCode == "NL")
        #expect(consent.paymentMethod?.card?.last4 == "1111")
        #expect(consent.paymentMethod?.card?.name == "")
        #expect(consent.paymentMethod?.card?.numberType == "PAN")
    }

    @Test func paymentModeHasNoConsentOptions() {
        let response = makeResponse(mode: .payment)
        #expect(response.paymentConsentOptions == nil)
    }

    @Test func paymentModeEnabledCreatesConsentOptions() {
        let response = makeResponse(
            mode: .payment,
            configuration: .init(
                paymentOptions: .init(
                    paymentMethodSave: .init(mode: .enabled, nextTriggeredBy: .merchant)
                )
            )
        )
        #expect(response.paymentConsentOptions?.nextTriggeredBy == .merchant)
    }

    @Test func paymentModeCollectConsentHasNoConsentOptions() {
        let response = makeResponse(
            mode: .payment,
            configuration: .init(
                paymentOptions: .init(paymentMethodSave: .init(mode: .collectConsent, nextTriggeredBy: .customer))
            )
        )
        #expect(response.paymentConsentOptions == nil)
    }

    @Test func paymentModeDisabledHasNoConsentOptions() {
        let response = makeResponse(
            mode: .payment,
            configuration: .init(
                paymentOptions: .init(paymentMethodSave: .init(mode: .disabled))
            )
        )
        #expect(response.paymentConsentOptions == nil)
    }

    @Test func paymentModeUnknownSaveModeHasNoConsentOptions() {
        let response = makeResponse(
            mode: .payment,
            configuration: .init(
                paymentOptions: .init(paymentMethodSave: .init(mode: .unknown("MERCHANT_ONLY")))
            )
        )
        #expect(response.paymentConsentOptions == nil)
    }

    @Test func subscriptionUsesMerchantTrigger() {
        let response = makeResponse(
            mode: .subscription,
            configuration: .init(
                paymentOptions: .init(paymentMethodSave: .init(nextTriggeredBy: .merchant))
            )
        )
        #expect(response.paymentConsentOptions?.nextTriggeredBy == .merchant)
    }

    @Test func setupDefaultsToCustomerTrigger() {
        let response = makeResponse(mode: .setup)
        #expect(response.paymentConsentOptions?.nextTriggeredBy == .customer)
    }

    @Test func billingDetailsAreNilWithoutCustomer() {
        #expect(makeResponse().billingDetails == nil)
    }

    @Test func billingDetailsAreNilWhenCustomerHasNoContact() {
        let response = makeResponse(
            customer: .init(name: "   ", address: .init(countryCode: "", city: ""))
        )
        #expect(response.billingDetails == nil)
    }

    @Test func billingDetailsSplitNameAndCopyAddress() {
        let response = makeResponse(
            customer: .init(
                name: "Jane Doe",
                email: "jane@example.com",
                phoneNumber: "+61 400",
                address: .init(
                    countryCode: "AU",
                    state: "NSW",
                    city: "Sydney",
                    street: "1 George St",
                    postcode: "2000"
                )
            )
        )
        let billing = response.billingDetails
        #expect(billing?.firstName == "Jane")
        #expect(billing?.lastName == "Doe")
        #expect(billing?.email == "jane@example.com")
        #expect(billing?.phoneNumber == "+61 400")
        #expect(billing?.address?.countryCode == "AU")
        #expect(billing?.address?.state == "NSW")
        #expect(billing?.address?.city == "Sydney")
        #expect(billing?.address?.street == "1 George St")
        #expect(billing?.address?.postcode == "2000")
    }

    @Test func billingDetailsKeepASingleName() {
        let response = makeResponse(customer: .init(name: "Jane"))
        #expect(response.billingDetails?.firstName == "Jane")
        #expect(response.billingDetails?.lastName == "")
        #expect(response.billingDetails?.address == nil)
    }

    @Test func decodeConfirmResponseAndPaymentResultResponse() throws {
        let data = Data("""
        {
            "sellerId": "fb7b9df1-8731-4f01-9f23-be8c4cf797d4",
            "uiMode": "HOSTED",
            "mode": "PAYMENT",
            "type": "PAYMENT",
            "status": "REQUESTED",
            "paymentStatus": "UNPAID",
            "locale": "ZH",
            "amount": 50.99,
            "baseAmount": 49.99,
            "currency": "USD",
            "expiresAt": "2026-10-27T09:37:58.582467Z",
            "successUrl": "https://www.airwallex.com",
            "backUrl": null,
            "configuration": {
                "availablePaymentMethodTypes": [],
                "paymentOptions": {
                    "paymentMethodTypes": null,
                    "paymentMethodSave": null,
                    "payByInvoiceEnabled": null,
                    "autoCapture": null,
                    "authorizationType": null,
                    "allowedCardNetworks": null
                },
                "hostedCompletionPage": { "display": true }
            },
            "customer": {
                "name": "Jane Buyer",
                "email": "buyer@example.com",
                "address": { "countryCode": "US" }
            },
            "dataCollection": {
                "billingAddress": false,
                "billingAddressCollectionMode": "MINIMUM_REQUIRED",
                "name": false,
                "email": false,
                "phoneNumber": false,
                "taxId": false
            },
            "customerId": "cus_sgst5ktsrhnlief4uy9",
            "paymentConsentId": "cst_top_level",
            "paymentIntent": {
                "id": "int_sgst8tbnbhnliuyrsao",
                "status": "REQUIRES_CUSTOMER_ACTION",
                "nextAction": {
                    "method": "GET",
                    "type": "redirect_iframe",
                    "url": "https://threeds-staging.airwallex.com/api/v1/pa/gateway/sg/domain_secure/redirect/int_sgst8tbnbhnliuyrsao/start?key=test"
                },
                "amount": 50.99,
                "baseAmount": 49.99,
                "currency": "USD",
                "customerId": "cus_sgst5ktsrhnlief4uy9"
            },
            "paymentConsent": null
        }
        """.utf8)

        let response = try JSONDecoder().decode(CheckoutSessionResponse.self, from: data)
        #expect(response.paymentIntent?.id == "int_sgst8tbnbhnliuyrsao")
        #expect(response.paymentIntent?.status == "REQUIRES_CUSTOMER_ACTION")
        #expect(response.paymentIntent?.amount == Decimal(string: "50.99"))
        #expect(response.paymentIntent?.baseAmount == Decimal(string: "49.99"))
        #expect(response.paymentIntent?.currency == "USD")
        #expect(response.paymentIntent?.customerId == "cus_sgst5ktsrhnlief4uy9")
        #expect(response.consentId == "cst_top_level")
        #expect(response.nextAction?.type == "redirect_iframe")
        #expect(response.nextAction?.method == "GET")
        #expect(
            response.nextAction?.url
                == "https://threeds-staging.airwallex.com/api/v1/pa/gateway/sg/domain_secure/redirect/int_sgst8tbnbhnliuyrsao/start?key=test"
        )
    }

    @Test func paymentResultResponseFallsBackToPaymentConsentNextActionAndId() {
        let response = CheckoutSessionResponse(
            sellerId: "seller",
            uiMode: "HOSTED",
            mode: .setup,
            status: .requested,
            expiresAt: "2026-10-26T00:00:00Z",
            configuration: .init(),
            dataCollection: .init(),
            paymentConsentId: "",
            paymentConsent: PaymentConsent(
                id: "cst_setup_123",
                status: .requiresCustomerAction,
                nextAction: NextAction(
                    type: "call_sdk",
                    url: "https://example.com/setup",
                    fallbackUrl: "https://example.com/fallback",
                    method: "POST",
                    stage: "verify",
                    data: [
                        "appId": "wx_123",
                        "timeStamp": 100,
                        "nestedObject": ["camelCaseKey": "preserved"]
                    ],
                    qrcode: "qr_value"
                )
            )
        )

        #expect(response.consentId == "cst_setup_123")
        #expect(response.nextAction?.type == "call_sdk")
        #expect(response.nextAction?.url == "https://example.com/setup")
        #expect(response.nextAction?.fallbackUrl == "https://example.com/fallback")
        #expect(response.nextAction?.method == "POST")
        #expect(response.nextAction?.stage == "verify")
        #expect(response.nextAction?.payload?["appId"] as? String == "wx_123")
        #expect(response.nextAction?.payload?["timeStamp"] as? Int == 100)
        let nested = response.nextAction?.payload?["nestedObject"] as? [String: Any]
        #expect(nested?["camelCaseKey"] as? String == "preserved")
    }

    @Test func objCModelToSwiftModelConversions() {
        let awxAddress = AWXAddress()
        awxAddress.countryCode = "US"
        awxAddress.state = "CA"
        awxAddress.city = "SF"
        awxAddress.street = "1 Market St"
        awxAddress.postcode = "94105"

        let awxBilling = AWXPlaceDetails()
        awxBilling.firstName = "Jane"
        awxBilling.lastName = "Doe"
        awxBilling.email = "jane@example.com"
        awxBilling.phoneNumber = "+14155550100"
        awxBilling.address = awxAddress

        let awxCard = AWXCard()
        awxCard.number = "4242424242424242"
        awxCard.expiryMonth = "12"
        awxCard.expiryYear = "2030"
        awxCard.name = "Jane Doe"
        awxCard.cvc = "123"
        awxCard.bin = "424242"
        awxCard.brand = "visa"
        awxCard.last4 = "4242"
        awxCard.fingerprint = "fp_123"
        awxCard.numberType = "PAN"

        let awxMethod = AWXPaymentMethod()
        awxMethod.type = "card"
        awxMethod.id = "mtd_1"
        awxMethod.card = awxCard
        awxMethod.billing = awxBilling

        let awxConsent = AWXPaymentConsent()
        awxConsent.id = "cst_1"
        awxConsent.requestId = "req_1"
        awxConsent.customerId = "cus_1"
        awxConsent.nextTriggeredBy = "customer"
        awxConsent.merchantTriggerReason = "unscheduled"
        awxConsent.status = "VERIFIED"
        awxConsent.createdAt = "2026-10-28T00:00:00Z"
        awxConsent.updatedAt = "2026-10-28T01:00:00Z"
        awxConsent.clientSecret = "cst_secret"
        awxConsent.paymentMethod = awxMethod

        let consent = PaymentConsent(awxConsent)
        #expect(consent.id == "cst_1")
        #expect(consent.nextTriggeredBy == .customer)
        #expect(consent.status == .verified)
        #expect(consent.paymentMethod?.type == "card")
        #expect(consent.paymentMethod?.id == "mtd_1")
        #expect(consent.paymentMethod?.card?.number == "4242424242424242")
        #expect(consent.paymentMethod?.card?.cvc == "123")
        #expect(consent.paymentMethod?.card?.brand == "visa")
        #expect(consent.paymentMethod?.card?.fingerprint == "fp_123")
        #expect(consent.paymentMethod?.card?.billing?.firstName == "Jane")
        #expect(consent.paymentMethod?.card?.billing?.lastName == "Doe")
        #expect(consent.paymentMethod?.card?.billing?.email == "jane@example.com")
        #expect(consent.paymentMethod?.card?.billing?.address?.countryCode == "US")
    }

    private func makeResponse(
        mode: CheckoutSessionResponse.Mode = .payment,
        customerId: String? = "cus_1",
        configuration: CheckoutSessionResponse.Configuration = .init(),
        customer: ContactInfo? = nil
    ) -> CheckoutSessionResponse {
        CheckoutSessionResponse(
            sellerId: "seller",
            uiMode: "HOSTED",
            mode: mode,
            status: .requested,
            expiresAt: "2026-10-26T00:00:00Z",
            configuration: configuration,
            dataCollection: .init(
                billingAddress: false,
                name: false,
                email: false,
                phoneNumber: false,
                taxId: false
            ),
            customerId: customerId,
            customer: customer
        )
    }
}
