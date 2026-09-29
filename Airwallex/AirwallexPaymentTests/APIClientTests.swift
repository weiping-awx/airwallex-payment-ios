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
    func testResolvedBaseURLUsesMode() {
        let intent = AWXPaymentIntent()
        let session = Session(paymentIntent: intent, countryCode: "AU", mode: .demoMode)
        XCTAssertEqual(session.resolvedBaseURL.absoluteString, "https://api-demo.airwallex.com/")

        session.mode = .stagingMode
        XCTAssertEqual(session.resolvedBaseURL.absoluteString, "https://api-staging.airwallex.com/")

        session.mode = .productionMode
        XCTAssertEqual(session.resolvedBaseURL.absoluteString, "https://api.airwallex.com/")

        session.mode = .previewMode
        XCTAssertEqual(session.resolvedBaseURL.absoluteString, "https://api.sandbox.airwallex.com/")
    }

    func testResolvedBaseURLPrefersCustomHost() {
        let intent = AWXPaymentIntent()
        let session = Session(
            paymentIntent: intent,
            countryCode: "AU",
            mode: .productionMode,
            baseURL: URL(string: "https://example.test")
        )
        XCTAssertEqual(session.resolvedBaseURL.absoluteString, "https://example.test/")
    }

    func testAccountIDIsNilForInvalidPayload() {
        XCTAssertNil(ClientSecret.accountID(from: ""))
        XCTAssertNil(ClientSecret.accountID(from: "asdf.{\"account_id\":\"account_id\"}"))
    }

    func testAccountIDFromClientSecret() {
        let secret = "a.eyJ0eXBlIjoiY2xpZW50LXNlY3JldCIsInBhZGMiOiJISyIsImFjY291bnRfaWQiOiI1YTFkNjAyMi0yZmJiLTRhNWUtYTQyOC1kM2FlOGEyNmExMjMiLCJidXNpbmVzc19uYW1lIjoiRGVtbyBmb3IifQ"
        XCTAssertEqual(ClientSecret.accountID(from: secret), "5a1d6022-2fbb-4a5e-a428-d3ae8a26a123")
    }

    func testSendUsesSessionHostAndIntentSecret() throws {
        let intent = AWXPaymentIntent()
        intent.clientSecret = "secret-value"
        let session = Session(paymentIntent: intent, countryCode: "AU", mode: .demoMode)
        let client = APIClient(session: session)
        let urlRequest = try client.makeURLRequest(for: AWXGetPaymentMethodTypesRequest())

        XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "client-secret"), "secret-value")
        XCTAssertEqual(urlRequest.url?.host, "api-demo.airwallex.com")
    }

    func testCredentialSelectsIntentSecretOrCheckoutToken() throws {
        let intent = AWXPaymentIntent()
        intent.clientSecret = "intent-secret"
        let session = Session(paymentIntent: intent, countryCode: "AU", mode: .demoMode)
        session.checkoutToken = "checkout-token"
        let client = APIClient(session: session)
        let intentRequest = try client.makeURLRequest(for: AWXGetPaymentMethodTypesRequest())
        let checkoutRequest = try client.makeURLRequest(for: CheckoutTokenPaymentMethodTypesRequest())

        XCTAssertEqual(intentRequest.value(forHTTPHeaderField: "client-secret"), "intent-secret")
        XCTAssertEqual(checkoutRequest.value(forHTTPHeaderField: "client-secret"), "checkout-token")
    }

    func testEnsurePaymentIntentUpdatesOnlyClientSecret() async throws {
        let provider = FixedSecretIntentProvider(clientSecret: "replaced-intent-secret")
        let session = Session(paymentIntentProvider: provider, countryCode: "AU", mode: .demoMode)
        session.checkoutToken = "checkout-token"
        let client = APIClient(session: session)

        let checkoutRequest = try client.makeURLRequest(for: CheckoutTokenPaymentMethodTypesRequest())
        XCTAssertEqual(checkoutRequest.value(forHTTPHeaderField: "client-secret"), "checkout-token")

        _ = try await session.ensurePaymentIntent()

        let intentRequest = try client.makeURLRequest(for: AWXGetPaymentMethodTypesRequest())
        let checkoutRequestAfter = try client.makeURLRequest(for: CheckoutTokenPaymentMethodTypesRequest())
        XCTAssertEqual(intentRequest.value(forHTTPHeaderField: "client-secret"), "replaced-intent-secret")
        XCTAssertEqual(checkoutRequestAfter.value(forHTTPHeaderField: "client-secret"), "checkout-token")
    }

    func testMissingCheckoutTokenOmitsClientSecretHeader() throws {
        let intent = AWXPaymentIntent()
        intent.clientSecret = "intent-secret"
        let session = Session(paymentIntent: intent, countryCode: "AU", mode: .demoMode)
        let client = APIClient(session: session)

        let urlRequest = try client.makeURLRequest(for: CheckoutTokenPaymentMethodTypesRequest())

        XCTAssertNil(urlRequest.value(forHTTPHeaderField: "client-secret"))
    }
}

private final class CheckoutTokenPaymentMethodTypesRequest: AWXGetPaymentMethodTypesRequest, APICredentialProviding {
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
