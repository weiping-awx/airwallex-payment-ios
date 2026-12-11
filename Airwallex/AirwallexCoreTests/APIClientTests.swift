//
//  APIClientTests.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 2026/9/28.
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCore
import XCTest

final class APIClientTests: XCTestCase {
    func testAccountIDIsNilForInvalidPayload() {
        XCTAssertNil(ClientSecret.accountID(from: ""))
        XCTAssertNil(ClientSecret.accountID(from: "asdf.{\"account_id\":\"account_id\"}"))
    }

    func testAccountIDFromClientSecret() {
        let secret = "a.eyJ0eXBlIjoiY2xpZW50LXNlY3JldCIsInBhZGMiOiJISyIsImFjY291bnRfaWQiOiI1YTFkNjAyMi0yZmJiLTRhNWUtYTQyOC1kM2FlOGEyNmExMjMiLCJidXNpbmVzc19uYW1lIjoiRGVtbyBmb3IifQ"
        XCTAssertEqual(ClientSecret.accountID(from: secret), "5a1d6022-2fbb-4a5e-a428-d3ae8a26a123")
    }

    func testBusinessNameFromClientSecret() {
        XCTAssertNil(ClientSecret.businessName(from: nil))
        XCTAssertNil(ClientSecret.businessName(from: ""))
        XCTAssertNil(ClientSecret.businessName(from: "asdf.{\"business_name\":\"Demo\"}"))

        let secret = "a.eyJ0eXBlIjoiY2xpZW50LXNlY3JldCIsInBhZGMiOiJISyIsImFjY291bnRfaWQiOiI1YTFkNjAyMi0yZmJiLTRhNWUtYTQyOC1kM2FlOGEyNmExMjMiLCJidXNpbmVzc19uYW1lIjoiRGVtbyBmb3IifQ"
        XCTAssertEqual(ClientSecret.businessName(from: secret), "Demo for")

        let base64URLPayload = Data(#"{"business_name":"Café >>> ???"}"#.utf8)
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        XCTAssertTrue(base64URLPayload.contains("-") || base64URLPayload.contains("_"))
        XCTAssertEqual(ClientSecret.businessName(from: "header.\(base64URLPayload).sig"), "Café >>> ???")
    }

    func testSendUsesBaseURLAndIntentSecret() throws {
        let intent = PaymentIntent(id: "int_test", status: .requiresPaymentMethod, clientSecret: "secret-value")
        let session = Session(paymentIntent: intent, countryCode: "AU")
        let client = makeClient(baseURL: URL(string: "https://api-demo.airwallex.com/")!) { kind in
            switch kind {
            case .clientSecret:
                return session.paymentIntent?.clientSecret
            case .checkoutToken:
                return session.checkoutToken
            }
        }
        let urlRequest = try client.makeURLRequest(for: GetPaymentMethodTypesRequest())

        XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "client-secret"), "secret-value")
        XCTAssertEqual(urlRequest.url?.host, "api-demo.airwallex.com")
    }

    func testCredentialSelectsIntentSecretOrCheckoutToken() throws {
        let intent = PaymentIntent(id: "int_test", status: .requiresPaymentMethod, clientSecret: "intent-secret")
        let intentSession = Session(paymentIntent: intent, countryCode: "AU")
        let checkoutSession = Session(checkoutToken: "checkout-token")
        let client = makeClient { kind in
            switch kind {
            case .clientSecret:
                return intentSession.paymentIntent?.clientSecret
            case .checkoutToken:
                return checkoutSession.checkoutToken
            }
        }
        let intentRequest = try client.makeURLRequest(for: GetPaymentMethodTypesRequest())
        let checkoutRequest = try client.makeURLRequest(for: RequestCheckoutSessionRequest())

        XCTAssertEqual(intentRequest.value(forHTTPHeaderField: "client-secret"), "intent-secret")
        XCTAssertEqual(intentRequest.url?.host, "api-demo.airwallex.com")
        XCTAssertNil(checkoutRequest.value(forHTTPHeaderField: "client-secret"))
        XCTAssertEqual(checkoutRequest.value(forHTTPHeaderField: "Authorization"), "Bearer checkout-token")
    }

    func testCheckoutRequestUsesCheckoutHostAndBearerToken() throws {
        let client = makeClient(
            baseURL: URL(string: "https://api-staging.airwallex.com/")!,
            checkoutBaseURL: URL(string: "https://checkout-staging.airwallex.com/")!
        ) { kind in
            kind == .checkoutToken ? "jwt.tok" : "should-not-be-sent"
        }
        let urlRequest = try client.makeURLRequest(for: RequestCheckoutSessionRequest())

        XCTAssertEqual(
            urlRequest.url?.absoluteString,
            "https://checkout-staging.airwallex.com/api/v1/payer/checkout_sessions/request"
        )
        XCTAssertEqual(urlRequest.httpMethod, "POST")
        XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "Authorization"), "Bearer jwt.tok")
        XCTAssertNil(urlRequest.value(forHTTPHeaderField: "client-secret"))
        XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "x-api-version"), "2026-08-21")
        XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "User-Agent"), "Airwallex-iOS-SDK")
        XCTAssertNil(urlRequest.httpBody)
    }

    func testRetrieveCheckoutSessionUsesCheckoutHostBearerTokenAndGet() throws {
        let client = makeClient(
            baseURL: URL(string: "https://api-staging.airwallex.com/")!,
            checkoutBaseURL: URL(string: "https://checkout-staging.airwallex.com/")!
        ) { kind in
            kind == .checkoutToken ? "jwt.tok" : "should-not-be-sent"
        }
        let urlRequest = try client.makeURLRequest(for: RetrieveCheckoutSessionRequest())

        XCTAssertEqual(
            urlRequest.url?.absoluteString,
            "https://checkout-staging.airwallex.com/api/v1/payer/checkout_sessions"
        )
        XCTAssertEqual(urlRequest.httpMethod, "GET")
        XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "Authorization"), "Bearer jwt.tok")
        XCTAssertNil(urlRequest.value(forHTTPHeaderField: "client-secret"))
        XCTAssertNil(urlRequest.httpBody)
    }

    func testRetrievePaymentIntentUsesPaymentHostClientSecretAndGet() throws {
        let client = makeClient(
            baseURL: URL(string: "https://api-staging.airwallex.com/")!,
            checkoutBaseURL: URL(string: "https://checkout-staging.airwallex.com/")!
        ) { kind in
            kind == .clientSecret ? "pa-secret" : "should-not-be-sent"
        }
        let request = RetrievePaymentIntentRequest(intentId: "int_123")
        let urlRequest = try client.makeURLRequest(for: request)

        XCTAssertEqual(
            urlRequest.url?.absoluteString,
            "https://api-staging.airwallex.com/api/v1/pa/payment_intents/int_123"
        )
        XCTAssertEqual(urlRequest.httpMethod, "GET")
        XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "client-secret"), "pa-secret")
        XCTAssertNil(urlRequest.value(forHTTPHeaderField: "Authorization"))
        XCTAssertNil(urlRequest.httpBody)
    }

    func testEnsurePaymentIntentUpdatesOnlyClientSecret() async throws {
        let provider = PaymentIntentProvider(
            amount: 1,
            currency: "AUD",
            customerId: "customer"
        ) {
            PaymentIntent(
                id: "intent_id",
                status: .requiresPaymentMethod,
                amount: 1,
                currency: "AUD",
                customerId: "customer",
                clientSecret: "replaced-intent-secret"
            )
        }
        let session = Session(paymentIntentProvider: provider, countryCode: "AU")
        let client = makeClient { kind in
            switch kind {
            case .clientSecret:
                return session.paymentIntent?.clientSecret
            case .checkoutToken:
                return session.checkoutToken
            }
        }
        let context = PaymentContext(session: session, apiClient: client)

        let checkoutRequest = try client.makeURLRequest(for: RequestCheckoutSessionRequest())
        XCTAssertNil(checkoutRequest.value(forHTTPHeaderField: "client-secret"))
        XCTAssertNil(checkoutRequest.value(forHTTPHeaderField: "Authorization"))

        _ = try await context.ensurePaymentIntent()

        let intentRequest = try client.makeURLRequest(for: GetPaymentMethodTypesRequest())
        let checkoutRequestAfter = try client.makeURLRequest(for: RequestCheckoutSessionRequest())
        XCTAssertEqual(intentRequest.value(forHTTPHeaderField: "client-secret"), "replaced-intent-secret")
        XCTAssertNil(checkoutRequestAfter.value(forHTTPHeaderField: "client-secret"))
        XCTAssertNil(checkoutRequestAfter.value(forHTTPHeaderField: "Authorization"))
    }

    func testMissingCheckoutTokenOmitsClientSecretHeader() throws {
        let client = makeClient { kind in
            switch kind {
            case .clientSecret:
                return "intent-secret"
            case .checkoutToken:
                return nil
            }
        }

        let urlRequest = try client.makeURLRequest(for: RequestCheckoutSessionRequest())

        XCTAssertNil(urlRequest.value(forHTTPHeaderField: "client-secret"))
        XCTAssertNil(urlRequest.value(forHTTPHeaderField: "Authorization"))
    }

    func testConfirmCheckoutSessionRequestUsesCheckoutHostBearerTokenAndCamelCaseBody() throws {
        let client = makeClient(
            baseURL: URL(string: "https://api-staging.airwallex.com/")!,
            checkoutBaseURL: URL(string: "https://checkout-staging.airwallex.com/")!
        ) { kind in
            kind == .checkoutToken ? "jwt.tok" : "should-not-be-sent"
        }

        let request = ConfirmPaymentRequest(
            target: .checkoutSession,
            requestId: "req_123",
            customerId: "cus_456",
            paymentConsentId: "cst_789",
            paymentMethod: PaymentMethod(
                type: "card",
                id: "mtd_111",
                card: Card(
                    number: "4242424242424242",
                    expiryMonth: "12",
                    expiryYear: "2030",
                    cvc: "123",
                    name: "Jane Buyer",
                    billing: ContactInfo(
                        firstName: "Jane",
                        lastName: "Buyer",
                        email: "buyer@example.com",
                        phoneNumber: "+14155550100",
                        address: Address(
                            countryCode: "US",
                            state: "CA",
                            city: "San Francisco",
                            street: "1 Market St",
                            postcode: "94105"
                        )
                    )
                )
            ),
            paymentMethodOptions: PaymentMethodOptions(card: .init(autoCapture: true)),
            returnUrl: "https://www.airwallex.com",
            deviceData: Device(deviceId: "dev_999"),
            paymentConsent: PaymentConsentOptions(
                nextTriggeredBy: .merchant,
                merchantTriggerReason: .scheduled
            )
        )

        let urlRequest = try client.makeURLRequest(for: request)
        XCTAssertEqual(
            urlRequest.url?.absoluteString,
            "https://checkout-staging.airwallex.com/api/v1/payer/checkout_sessions/confirm"
        )
        XCTAssertEqual(urlRequest.httpMethod, "POST")
        XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "Authorization"), "Bearer jwt.tok")
        XCTAssertNil(urlRequest.value(forHTTPHeaderField: "client-secret"))

        let bodyData = try XCTUnwrap(urlRequest.httpBody)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: bodyData) as? [String: Any])

        XCTAssertEqual(json["requestId"] as? String, "req_123")
        XCTAssertEqual(json["customerId"] as? String, "cus_456")
        XCTAssertEqual(json["paymentConsentId"] as? String, "cst_789")
        XCTAssertEqual(json["returnUrl"] as? String, "https://www.airwallex.com")

        let methodJSON = try XCTUnwrap(json["paymentMethod"] as? [String: Any])
        XCTAssertEqual(methodJSON["type"] as? String, "card")
        XCTAssertEqual(methodJSON["id"] as? String, "mtd_111")

        let cardJSON = try XCTUnwrap(methodJSON["card"] as? [String: Any])
        XCTAssertEqual(cardJSON["number"] as? String, "4242424242424242")
        XCTAssertEqual(cardJSON["expiryMonth"] as? String, "12")
        XCTAssertEqual(cardJSON["expiryYear"] as? String, "2030")
        XCTAssertEqual(cardJSON["name"] as? String, "Jane Buyer")
        XCTAssertEqual(cardJSON["cvc"] as? String, "123")

        let billingJSON = try XCTUnwrap(cardJSON["billing"] as? [String: Any])
        XCTAssertEqual(billingJSON["firstName"] as? String, "Jane")
        XCTAssertEqual(billingJSON["lastName"] as? String, "Buyer")
        XCTAssertEqual(billingJSON["email"] as? String, "buyer@example.com")
        XCTAssertEqual(billingJSON["phoneNumber"] as? String, "+14155550100")

        let addressJSON = try XCTUnwrap(billingJSON["address"] as? [String: Any])
        XCTAssertEqual(addressJSON["countryCode"] as? String, "US")
        XCTAssertEqual(addressJSON["state"] as? String, "CA")
        XCTAssertEqual(addressJSON["city"] as? String, "San Francisco")
        XCTAssertEqual(addressJSON["street"] as? String, "1 Market St")
        XCTAssertEqual(addressJSON["postcode"] as? String, "94105")

        let optionsJSON = try XCTUnwrap(json["paymentMethodOptions"] as? [String: Any])
        let optionsCardJSON = try XCTUnwrap(optionsJSON["card"] as? [String: Any])
        XCTAssertEqual(optionsCardJSON["autoCapture"] as? Bool, true)

        let deviceJSON = try XCTUnwrap(json["deviceData"] as? [String: Any])
        XCTAssertEqual(deviceJSON["deviceId"] as? String, "dev_999")
        let mobileJSON = try XCTUnwrap(deviceJSON["mobile"] as? [String: Any])
        XCTAssertNotNil(mobileJSON["osType"])
        XCTAssertNotNil(mobileJSON["deviceModel"])
        XCTAssertNotNil(mobileJSON["osVersion"])

        let integrationJSON = try XCTUnwrap(json["integrationData"] as? [String: Any])
        XCTAssertEqual(integrationJSON["type"] as? String, "mobile_sdk")
        XCTAssertEqual(integrationJSON["version"] as? String, "ios-release-\(SDKVersion.current)")

        let consentJSON = try XCTUnwrap(json["paymentConsent"] as? [String: Any])
        XCTAssertEqual(consentJSON["nextTriggeredBy"] as? String, "merchant")
        XCTAssertEqual(consentJSON["merchantTriggerReason"] as? String, "scheduled")
    }

    func testConfirmPaymentIntentRequestUsesPaymentHostClientSecretAndSnakeCaseBody() throws {
        let client = makeClient(
            baseURL: URL(string: "https://api-staging.airwallex.com/")!,
            checkoutBaseURL: URL(string: "https://checkout-staging.airwallex.com/")!
        ) { kind in
            kind == .clientSecret ? "pa-secret" : "should-not-be-sent"
        }

        let request = ConfirmPaymentRequest(
            paymentIntentId: "int_123",
            requestId: "req_123",
            customerId: "cus_456",
            paymentConsentId: "cst_789",
            paymentMethod: PaymentMethod(
                type: "card",
                id: "mtd_111",
                card: Card(
                    number: "4242424242424242",
                    expiryMonth: "12",
                    expiryYear: "2030",
                    cvc: "123",
                    name: "Jane Buyer",
                    billing: ContactInfo(
                        firstName: "Jane",
                        lastName: "Buyer",
                        address: Address(countryCode: "")
                    )
                )
            ),
            paymentMethodOptions: PaymentMethodOptions(card: .init(autoCapture: false)),
            returnUrl: "https://www.airwallex.com",
            paymentConsent: PaymentConsentOptions(
                nextTriggeredBy: .merchant,
                merchantTriggerReason: .scheduled
            )
        )

        let urlRequest = try client.makeURLRequest(for: request)
        XCTAssertEqual(
            urlRequest.url?.absoluteString,
            "https://api-staging.airwallex.com/api/v1/pa/payment_intents/int_123/confirm"
        )
        XCTAssertEqual(urlRequest.httpMethod, "POST")
        XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "client-secret"), "pa-secret")
        XCTAssertNil(urlRequest.value(forHTTPHeaderField: "Authorization"))

        let bodyData = try XCTUnwrap(urlRequest.httpBody)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: bodyData) as? [String: Any])

        XCTAssertNil(json["payment_intent_id"])
        XCTAssertEqual(json["request_id"] as? String, "req_123")
        XCTAssertEqual(json["customer_id"] as? String, "cus_456")
        XCTAssertEqual(json["payment_consent_id"] as? String, "cst_789")
        XCTAssertEqual(json["return_url"] as? String, "https://www.airwallex.com")

        let methodJSON = try XCTUnwrap(json["payment_method"] as? [String: Any])
        let cardJSON = try XCTUnwrap(methodJSON["card"] as? [String: Any])
        XCTAssertEqual(cardJSON["expiry_month"] as? String, "12")
        XCTAssertEqual(cardJSON["expiry_year"] as? String, "2030")
        let billingJSON = try XCTUnwrap(cardJSON["billing"] as? [String: Any])
        XCTAssertEqual(billingJSON["first_name"] as? String, "Jane")
        XCTAssertNil(billingJSON["address"])

        let optionsJSON = try XCTUnwrap(json["payment_method_options"] as? [String: Any])
        let optionsCardJSON = try XCTUnwrap(optionsJSON["card"] as? [String: Any])
        XCTAssertEqual(optionsCardJSON["auto_capture"] as? Bool, false)

        let consentJSON = try XCTUnwrap(json["payment_consent"] as? [String: Any])
        XCTAssertEqual(consentJSON["next_triggered_by"] as? String, "merchant")
        XCTAssertEqual(consentJSON["merchant_trigger_reason"] as? String, "scheduled")
    }

    func testConfirmCheckoutSessionRequestEncodesAdditionalParamsInCamelCase() throws {
        let request = ConfirmPaymentRequest(
            target: .checkoutSession,
            customerId: "",
            paymentConsentId: "",
            paymentMethod: PaymentMethod(
                type: "online_banking",
                additionalParams: [
                    "bank_name": "INGBNL2A",
                    "shopper_name": "Jane Buyer",
                    "billing": ["first_name": "Jane", "address": ["country_code": "NL"]]
                ]
            )
        )

        let urlRequest = try makeClient { _ in nil }.makeURLRequest(for: request)
        let data = try XCTUnwrap(urlRequest.httpBody)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(json["customerId"] as? String, "")
        XCTAssertEqual(json["paymentConsentId"] as? String, "")

        let methodJSON = try XCTUnwrap(json["paymentMethod"] as? [String: Any])
        XCTAssertEqual(methodJSON["type"] as? String, "online_banking")
        let lpmJSON = try XCTUnwrap(methodJSON["onlineBanking"] as? [String: Any])
        XCTAssertEqual(lpmJSON["bankName"] as? String, "INGBNL2A")
        XCTAssertEqual(lpmJSON["shopperName"] as? String, "Jane Buyer")
        let billingJSON = try XCTUnwrap(lpmJSON["billing"] as? [String: Any])
        XCTAssertEqual(billingJSON["firstName"] as? String, "Jane")
        let addressJSON = try XCTUnwrap(billingJSON["address"] as? [String: Any])
        XCTAssertEqual(addressJSON["countryCode"] as? String, "NL")
    }

    private func makeClient(
        baseURL: URL = URL(string: "https://api-demo.airwallex.com/")!,
        checkoutBaseURL: URL = URL(string: "https://checkout-demo.airwallex.com/")!,
        credential: @escaping (APICredential) -> String?
    ) -> APIClient {
        APIClient(
            baseURL: baseURL,
            checkoutBaseURL: checkoutBaseURL,
            credential: credential
        )
    }
}
