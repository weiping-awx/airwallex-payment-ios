//
//  APIRequestTests.swift
//  AirwallexCoreTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCore
import Foundation
import Testing

@Suite
struct APIRequestTests {
    @Test func eventNameStripsRequestAndSnakeCasesTheTypeName() {
        #expect(GetPaymentConsentsRequest(customerId: "cus_1").eventName == "get_payment_consents")
        #expect(GetPaymentMethodTypesRequest().eventName == "get_payment_method_types")
        #expect(GetPaymentMethodSchemaRequest(name: "ideal").eventName == "get_payment_method_schema")
        #expect(GetAvailableBanksRequest(paymentMethodType: "ideal").eventName == "get_available_banks")
        #expect(ConfirmPaymentRequest(paymentIntentId: "int_1").eventName == "confirm_payment")
        #expect(ConfirmPaymentRequest(target: .checkoutSession).eventName == "confirm_payment")
        #expect(DisablePaymentConsentRequest(id: "cst_1").eventName == "disable_payment_consent")
        #expect(RequestCheckoutSessionRequest().eventName == "request_checkout_session")
        #expect(RetrieveCheckoutSessionRequest().eventName == "retrieve_checkout_session")
        #expect(RetrievePaymentIntentRequest(intentId: "int_1").eventName == "retrieve_payment_intent")
    }

    @Test func confirmPaymentRequestRoutesByTargetEvenWithEmptyPaymentIntentId() throws {
        let client = APIClient(
            baseURL: URL(string: "https://api-staging.airwallex.com/")!,
            checkoutBaseURL: URL(string: "https://checkout-staging.airwallex.com/")!,
            credential: { kind in
                switch kind {
                case .clientSecret:
                    return "pa-secret"
                case .checkoutToken:
                    return "checkout-token"
                }
            }
        )

        let request = ConfirmPaymentRequest(
            paymentIntentId: "",
            requestId: "req_empty_intent",
            customerId: "cus_1"
        )
        #expect(request.target == .paymentIntent(id: ""))
        #expect(request.paymentIntentId == "")
        #expect(request.requestId == "req_empty_intent")
        #expect(request.baseURL == .payment)
        #expect(request.credential == .clientSecret)

        let urlRequest = try client.makeURLRequest(for: request)
        #expect(urlRequest.url?.absoluteString == "https://api-staging.airwallex.com/api/v1/pa/payment_intents//confirm")
        #expect(urlRequest.value(forHTTPHeaderField: "client-secret") == "pa-secret")
        #expect(urlRequest.value(forHTTPHeaderField: "Authorization") == nil)

        let body = try #require(urlRequest.httpBody)
        let json = try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(json["request_id"] as? String == "req_empty_intent")
        #expect(json["customer_id"] as? String == "cus_1")
        #expect(json["requestId"] == nil)
    }

    @Test func confirmPaymentRequestMirrorsTargetInPaymentIntentId() {
        let intentRequest = ConfirmPaymentRequest(paymentIntentId: "int_123", requestId: "req_1")
        #expect(intentRequest.target == .paymentIntent(id: "int_123"))
        #expect(intentRequest.paymentIntentId == "int_123")
        #expect(intentRequest.requestId == "req_1")

        let checkoutRequest = ConfirmPaymentRequest(target: .checkoutSession, requestId: "req_2")
        #expect(checkoutRequest.target == .checkoutSession)
        #expect(checkoutRequest.paymentIntentId == nil)
        #expect(checkoutRequest.requestId == "req_2")
    }

    @Test func disablePaymentConsentRequestAcceptsCustomRequestId() throws {
        let request = DisablePaymentConsentRequest(id: "cst_1", requestId: "req_disable_1")
        #expect(request.id == "cst_1")
        #expect(request.requestId == "req_disable_1")

        let data = try #require(try request.encodedData())
        let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: String])
        #expect(json == ["request_id": "req_disable_1"])
    }
}
