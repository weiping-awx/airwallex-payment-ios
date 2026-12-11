//
//  CheckoutSessionResponseModelTests.swift
//  AirwallexCoreTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCore
import Foundation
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
              "status": "AUTHORIZED",
              "paymentConsentId": "cst_sgstxmgqcho35i0zy99",
              "paymentIntentId": "int_sgstp594mhnvjkrlkk6"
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
        let noPaymentRequired = try JSONDecoder().decode(
            ConfirmCheckoutResponse.self,
            from: Data(#"{"amount":0,"currency":"USD","status":"COMPLETED","paymentStatus":"NO_PAYMENT_REQUIRED"}"#.utf8)
        )
        #expect(noPaymentRequired.status == .completed)
        #expect(noPaymentRequired.paymentStatus == .noPaymentRequired)
        #expect(noPaymentRequired.paymentStatus.rawValue == "NO_PAYMENT_REQUIRED")
        let unknown = try JSONDecoder().decode(
            ConfirmCheckoutResponse.self,
            from: Data(#"{"amount":1,"currency":"USD","status":"COMPLETED","paymentStatus":"PARTIALLY_PAID"}"#.utf8)
        )
        #expect(unknown.paymentStatus == .unknown("PARTIALLY_PAID"))
        #expect(response.paymentConsent == nil)
        #expect(response.paymentIntent?.id == "int_sgstp594mhnvjkrlkk6")
        #expect(response.paymentIntent?.status == .succeeded)
        #expect(response.paymentIntent?.latestPaymentAttempt?.id == "att_sgst5js4mhnvjkrp6ea_krlkk6")
        #expect(response.paymentIntent?.latestPaymentAttempt?.status == .authorized)
        #expect(response.paymentIntent?.latestPaymentAttempt?.paymentConsentId == "cst_sgstxmgqcho35i0zy99")
        #expect(response.paymentIntent?.latestPaymentAttempt?.paymentIntentId == "int_sgstp594mhnvjkrlkk6")
        #expect(response.paymentIntent?.nextAction == nil)
        #expect(response.nextAction == nil)
        #expect(response.consentId == "cst_sgstxmgqcho35i0zy99")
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
        #expect(unknown.nextTriggeredBy == NextTriggerBy(rawValue: "platform"))
        #expect(unknown.status == .unknown("SUSPENDED"))
        #expect(consent.paymentMethod?.id == "mtd_sgsttckrfhnw945ofb7")
        #expect(consent.paymentMethod?.type == "card")
        #expect(consent.paymentMethod?.card?.brand == "visa")
        #expect(consent.paymentMethod?.card?.expiryMonth == "03")
        #expect(consent.paymentMethod?.card?.expiryYear == "2033")
        #expect(consent.paymentMethod?.card?.fingerprint == "qwPGaVtAJ85dRyfAjRS8+PZuPZs=")
        #expect(consent.paymentMethod?.card?.last4 == "1111")
        #expect(consent.paymentMethod?.card?.name == "")
        #expect(consent.paymentMethod?.card?.numberType == .pan)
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
        #expect(response.paymentConsentOptions?.isOmittable == true)
    }

    @Test func paymentModeEnabledDefaultsToCustomerTrigger() {
        let response = makeResponse(
            mode: .payment,
            configuration: .init(
                paymentOptions: .init(
                    paymentMethodSave: .init(mode: .enabled)
                )
            )
        )
        #expect(response.paymentConsentOptions?.nextTriggeredBy == .customer)
        #expect(response.paymentConsentOptions?.isOmittable == true)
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

    @Test func subscriptionHasNoConsentOptions() {
        let response = makeResponse(
            mode: .subscription,
            configuration: .init(
                paymentOptions: .init(paymentMethodSave: .init(nextTriggeredBy: .merchant))
            )
        )
        #expect(response.paymentConsentOptions == nil)
    }

    @Test func setupDefaultsToMerchantTrigger() {
        let response = makeResponse(mode: .setup)
        #expect(response.paymentConsentOptions?.nextTriggeredBy == .merchant)
        #expect(response.paymentConsentOptions?.isOmittable == true)
    }

    @Test func checkoutButtonTypeMirrorsCheckoutUIResolution() {
        #expect(makeResponse(mode: .setup).checkoutButtonType == .save)
        #expect(makeResponse(mode: .payment, uiOptions: .init(submitType: .book)).checkoutButtonType == .book)
        #expect(makeResponse(mode: .subscription, uiOptions: .init(submitType: .save)).checkoutButtonType == .save)
        #expect(makeResponse(mode: .subscription).checkoutButtonType == .subscribe)
        #expect(makeResponse(mode: .payment).checkoutButtonType == nil)
        #expect(
            makeResponse(mode: .payment, uiOptions: .init(submitType: SubmitType(rawValue: "donate"))).checkoutButtonType == nil
        )
    }

    @Test func applePayButtonTypeFollowsCheckoutButtonType() {
        #expect(makeResponse(mode: .setup).applePayButtonType == .setUp)
        #expect(makeResponse(mode: .payment, uiOptions: .init(submitType: .book)).applePayButtonType == .book)
        #expect(makeResponse(mode: .subscription).applePayButtonType == .subscribe)
        #expect(makeResponse(mode: .payment, uiOptions: .init(submitType: .pay)).applePayButtonType == .plain)
        #expect(makeResponse(mode: .payment).applePayButtonType == nil)
        #expect(
            makeResponse(mode: .payment, uiOptions: .init(submitType: SubmitType(rawValue: "donate"))).applePayButtonType == nil
        )
    }

    @Test func decodePaymentMethodSaveNextTriggeredByCaseInsensitive() throws {
        let decoder = JSONDecoder()
        let merchant = try decoder.decode(
            CheckoutSessionResponse.PaymentMethodSave.self,
            from: Data(#"{"mode":"COLLECT_CONSENT","nextTriggeredBy":"MERCHANT"}"#.utf8)
        )
        #expect(merchant.nextTriggeredBy == .merchant)

        let customer = try decoder.decode(
            CheckoutSessionResponse.PaymentMethodSave.self,
            from: Data(#"{"mode":"ENABLED","nextTriggeredBy":"CUSTOMER"}"#.utf8)
        )
        #expect(customer.nextTriggeredBy == .customer)

        let unknown = try decoder.decode(
            CheckoutSessionResponse.PaymentMethodSave.self,
            from: Data(#"{"mode":"ENABLED","nextTriggeredBy":"PLATFORM"}"#.utf8)
        )
        #expect(unknown.nextTriggeredBy == NextTriggerBy(rawValue: "platform"))
    }

    @Test func confirmPaymentRequestOmitsOmittablePaymentConsent() throws {
        let request = ConfirmPaymentRequest(
            target: .checkoutSession,
            paymentConsent: PaymentConsentOptions(nextTriggeredBy: .merchant, isOmittable: true)
        )

        let data = try JSONEncoder().encode(request)
        let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(json["paymentConsent"] == nil)
    }

    @Test func confirmPaymentRequestEncodesNonOmittablePaymentConsent() throws {
        let request = ConfirmPaymentRequest(
            target: .checkoutSession,
            paymentConsent: PaymentConsentOptions(nextTriggeredBy: .merchant)
        )

        let data = try JSONEncoder().encode(request)
        let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let consent = try #require(json["paymentConsent"] as? [String: Any])
        #expect(consent["nextTriggeredBy"] as? String == "merchant")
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
        #expect(response.paymentIntent?.status == .requiresCustomerAction)
        #expect(response.paymentIntent?.amount == Decimal(string: "50.99"))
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
        #expect(response.nextAction?.data?["appId"] as? String == "wx_123")
        #expect(response.nextAction?.data?["timeStamp"] as? Int == 100)
        let nested = response.nextAction?.data?["nestedObject"] as? [String: Any]
        #expect(nested?["camelCaseKey"] as? String == "preserved")
    }

    private func makeResponse(
        mode: CheckoutSessionResponse.Mode = .payment,
        customerId: String? = "cus_1",
        configuration: CheckoutSessionResponse.Configuration = .init(),
        customer: ContactInfo? = nil,
        uiOptions: CheckoutSessionResponse.UIOptions? = nil
    ) -> CheckoutSessionResponse {
        CheckoutSessionResponse(
            sellerId: "seller",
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
            uiOptions: uiOptions,
            customer: customer
        )
    }
}
