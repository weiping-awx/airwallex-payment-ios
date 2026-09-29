//
//  APIClientTests.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 2026/9/28.
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexCoreSwift
@testable import AirwallexPayment
import XCTest

final class APIClientTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.resetMockResponses()
        super.tearDown()
    }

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

    func testSendUsesSessionHostAndIntentSecret() async {
        let intent = AWXPaymentIntent()
        intent.clientSecret = "secret-value"
        let session = Session(paymentIntent: intent, countryCode: "AU", mode: .demoMode)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        session.urlSessionConfiguration = configuration
        MockURLProtocol.mockFailure(delay: 0)

        let client = APIClient(session: session)
        _ = try? await client.send(AWXGetPaymentMethodTypesRequest())

        XCTAssertEqual(MockURLProtocol.lastRequest?.value(forHTTPHeaderField: "client-secret"), "secret-value")
        XCTAssertTrue(MockURLProtocol.lastRequest?.url?.host == "api-demo.airwallex.com")
    }
}
