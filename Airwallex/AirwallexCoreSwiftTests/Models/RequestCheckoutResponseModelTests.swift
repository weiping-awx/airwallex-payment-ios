//
//  RequestCheckoutResponseModelTests.swift
//  AirwallexCoreSwiftTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexCoreSwift
import XCTest

final class RequestCheckoutResponseModelTests: XCTestCase {
    func testPaymentModeHasNoConsentOptions() {
        let response = makeResponse(mode: .payment)
        XCTAssertNil(response.paymentConsentOptions)
    }

    func testSubscriptionUsesMerchantTrigger() {
        let response = makeResponse(
            mode: .subscription,
            configuration: .init(
                paymentOptions: .init(paymentMethodSave: .init(nextTriggeredBy: .merchant))
            )
        )
        XCTAssertEqual(response.paymentConsentOptions?.nextTriggeredBy, .merchant)
    }

    func testSetupDefaultsToCustomerTrigger() {
        let response = makeResponse(mode: .setup)
        XCTAssertEqual(response.paymentConsentOptions?.nextTriggeredBy, .customer)
    }

    func testBillingDetailsAreNilWithoutCustomer() {
        XCTAssertNil(makeResponse().billingDetails)
    }

    func testBillingDetailsAreNilWhenCustomerHasNoContact() {
        let response = makeResponse(
            customer: .init(name: "   ", address: .init(countryCode: "", city: ""))
        )
        XCTAssertNil(response.billingDetails)
    }

    func testBillingDetailsSplitNameAndCopyAddress() {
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
        XCTAssertEqual(billing?.firstName, "Jane")
        XCTAssertEqual(billing?.lastName, "Doe")
        XCTAssertEqual(billing?.email, "jane@example.com")
        XCTAssertEqual(billing?.phoneNumber, "+61 400")
        XCTAssertEqual(billing?.address?.countryCode, "AU")
        XCTAssertEqual(billing?.address?.state, "NSW")
        XCTAssertEqual(billing?.address?.city, "Sydney")
        XCTAssertEqual(billing?.address?.street, "1 George St")
        XCTAssertEqual(billing?.address?.postcode, "2000")
    }

    func testBillingDetailsKeepASingleName() {
        let response = makeResponse(customer: .init(name: "Jane"))
        XCTAssertEqual(response.billingDetails?.firstName, "Jane")
        XCTAssertEqual(response.billingDetails?.lastName, "")
        XCTAssertNil(response.billingDetails?.address)
    }

    func testDecodeConfirmResponseAndPaymentResultResponse() throws {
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

        let response = try JSONDecoder().decode(RequestCheckoutResponse.self, from: data)
        XCTAssertEqual(response.paymentIntent?.id, "int_sgst8tbnbhnliuyrsao")
        XCTAssertEqual(response.paymentIntent?.status, "REQUIRES_CUSTOMER_ACTION")
        XCTAssertEqual(response.paymentIntent?.amount, Decimal(string: "50.99"))
        XCTAssertEqual(response.paymentIntent?.baseAmount, Decimal(string: "49.99"))
        XCTAssertEqual(response.paymentIntent?.currency, "USD")
        XCTAssertEqual(response.paymentIntent?.customerId, "cus_sgst5ktsrhnlief4uy9")
        XCTAssertEqual(response.consentId, "cst_top_level")
        XCTAssertEqual(response.nextAction?.type, "redirect_iframe")
        XCTAssertEqual(response.nextAction?.method, "GET")
        XCTAssertEqual(
            response.nextAction?.url,
            "https://threeds-staging.airwallex.com/api/v1/pa/gateway/sg/domain_secure/redirect/int_sgst8tbnbhnliuyrsao/start?key=test"
        )
    }

    func testPaymentResultResponseFallsBackToPaymentConsentNextActionAndId() {
        let response = RequestCheckoutResponse(
            sellerId: "seller",
            uiMode: "HOSTED",
            mode: .setup,
            status: .requested,
            expiresAt: "2026-10-26T00:00:00Z",
            paymentConsentId: "",
            configuration: .init(),
            dataCollection: .init(),
            paymentConsent: PaymentConsent(
                id: "cst_setup_123",
                status: "REQUIRES_CUSTOMER_ACTION",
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

        XCTAssertEqual(response.consentId, "cst_setup_123")
        XCTAssertEqual(response.nextAction?.type, "call_sdk")
        XCTAssertEqual(response.nextAction?.url, "https://example.com/setup")
        XCTAssertEqual(response.nextAction?.fallbackUrl, "https://example.com/fallback")
        XCTAssertEqual(response.nextAction?.method, "POST")
        XCTAssertEqual(response.nextAction?.stage, "verify")
        XCTAssertEqual(response.nextAction?.payload?["appId"] as? String, "wx_123")
        XCTAssertEqual(response.nextAction?.payload?["timeStamp"] as? Int, 100)
        let nested = response.nextAction?.payload?["nestedObject"] as? [String: Any]
        XCTAssertEqual(nested?["camelCaseKey"] as? String, "preserved")
    }

    func testObjCModelToSwiftModelConversions() {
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
        awxMethod.customerId = "cus_1"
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
        XCTAssertEqual(consent.id, "cst_1")
        XCTAssertEqual(consent.requestId, "req_1")
        XCTAssertEqual(consent.customerId, "cus_1")
        XCTAssertEqual(consent.nextTriggeredBy, .customer)
        XCTAssertEqual(consent.merchantTriggerReason, .unscheduled)
        XCTAssertEqual(consent.status, "VERIFIED")
        XCTAssertEqual(consent.createdAt, "2026-10-28T00:00:00Z")
        XCTAssertEqual(consent.updatedAt, "2026-10-28T01:00:00Z")
        XCTAssertEqual(consent.clientSecret, "cst_secret")
        XCTAssertEqual(consent.paymentMethod?.type, "card")
        XCTAssertEqual(consent.paymentMethod?.id, "mtd_1")
        XCTAssertEqual(consent.paymentMethod?.customerId, "cus_1")
        XCTAssertEqual(consent.paymentMethod?.card?.number, "4242424242424242")
        XCTAssertEqual(consent.paymentMethod?.card?.cvc, "123")
        XCTAssertEqual(consent.paymentMethod?.card?.brand, "visa")
        XCTAssertEqual(consent.paymentMethod?.card?.fingerprint, "fp_123")
        XCTAssertEqual(consent.paymentMethod?.card?.billing?.firstName, "Jane")
        XCTAssertEqual(consent.paymentMethod?.card?.billing?.lastName, "Doe")
        XCTAssertEqual(consent.paymentMethod?.card?.billing?.email, "jane@example.com")
        XCTAssertEqual(consent.paymentMethod?.card?.billing?.address?.countryCode, "US")
    }

    private func makeResponse(
        mode: RequestCheckoutResponse.Mode = .payment,
        configuration: RequestCheckoutResponse.Configuration = .init(),
        customer: ContactInfo? = nil
    ) -> RequestCheckoutResponse {
        RequestCheckoutResponse(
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
            customer: customer
        )
    }
}
