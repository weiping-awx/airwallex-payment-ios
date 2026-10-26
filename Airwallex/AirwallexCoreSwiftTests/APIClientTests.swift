//
//  APIClientTests.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 2026/9/28.
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexCoreSwift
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

    func testSendUsesBaseURLAndIntentSecret() throws {
        let intent = AWXPaymentIntent()
        intent.clientSecret = "secret-value"
        let session = Session(paymentIntent: intent, countryCode: "AU")
        let client = makeClient(baseURL: URL(string: "https://api-demo.airwallex.com/")!) { kind in
            switch kind {
            case .clientSecret:
                return session.paymentIntent?.clientSecret
            case .checkoutToken:
                return session.checkoutToken
            }
        }
        let urlRequest = try client.makeURLRequest(for: AWXGetPaymentMethodTypesRequest())

        XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "client-secret"), "secret-value")
        XCTAssertEqual(urlRequest.url?.host, "api-demo.airwallex.com")
    }

    func testCredentialSelectsIntentSecretOrCheckoutToken() throws {
        let intent = AWXPaymentIntent()
        intent.clientSecret = "intent-secret"
        let intentSession = Session(paymentIntent: intent, countryCode: "AU")
        let checkoutSession = Session(checkoutToken: "checkout-token", countryCode: "AU")
        let client = makeClient { kind in
            switch kind {
            case .clientSecret:
                return intentSession.paymentIntent?.clientSecret
            case .checkoutToken:
                return checkoutSession.checkoutToken
            }
        }
        let intentRequest = try client.makeURLRequest(for: AWXGetPaymentMethodTypesRequest())
        let checkoutRequest = try client.makeURLRequest(for: CheckoutTokenPaymentMethodTypesRequest())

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

    func testEnsurePaymentIntentUpdatesOnlyClientSecret() async throws {
        let provider = FixedSecretIntentProvider(clientSecret: "replaced-intent-secret")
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

        let checkoutRequest = try client.makeURLRequest(for: CheckoutTokenPaymentMethodTypesRequest())
        XCTAssertNil(checkoutRequest.value(forHTTPHeaderField: "client-secret"))
        XCTAssertNil(checkoutRequest.value(forHTTPHeaderField: "Authorization"))

        _ = try await context.ensurePaymentIntent()

        let intentRequest = try client.makeURLRequest(for: AWXGetPaymentMethodTypesRequest())
        let checkoutRequestAfter = try client.makeURLRequest(for: CheckoutTokenPaymentMethodTypesRequest())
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

        let urlRequest = try client.makeURLRequest(for: CheckoutTokenPaymentMethodTypesRequest())

        XCTAssertNil(urlRequest.value(forHTTPHeaderField: "client-secret"))
        XCTAssertNil(urlRequest.value(forHTTPHeaderField: "Authorization"))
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

private final class CheckoutTokenPaymentMethodTypesRequest: AWXGetPaymentMethodTypesRequest, APIRequestDescribing {
    var credential: APICredential { .checkoutToken }
}

private final class FixedSecretIntentProvider: NSObject, PaymentIntentProvider {
    let customerId: String? = "customer"
    let currency = "AUD"
    let amount = NSDecimalNumber(value: 1)
    let clientSecret: String

    init(clientSecret: String) {
        self.clientSecret = clientSecret
    }

    func createPaymentIntent() async throws -> AWXPaymentIntent {
        let intent = AWXPaymentIntent()
        intent.customerId = customerId
        intent.currency = currency
        intent.amount = amount
        intent.id = "intent_id"
        intent.clientSecret = clientSecret
        return intent
    }
}
