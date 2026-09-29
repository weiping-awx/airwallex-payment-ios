//
//  MockAPIClient.swift
//  Airwallex
//
//  Created by Weiping Li on 2026/9/29.
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexCoreSwift
import Foundation

final class MockRequestHandler<Request, Response> {
    private(set) var requests: [Request] = []
    var handler: (Request) async throws -> Response

    init(name: String) {
        handler = { _ in throw MockAPIClient.unexpectedRequest(name) }
    }

    func call(_ request: Request) async throws -> Response {
        requests.append(request)
        return try await handler(request)
    }
}

package final class MockAPIClient: APIClientProtocol {
    package static func unexpectedRequest(_ name: String) -> NSError {
        NSError(
            domain: AWXSDKErrorDomain,
            code: -1,
            userInfo: [NSLocalizedDescriptionKey: "Unexpected \(name) request."]
        )
    }

    let confirmPaymentIntent = MockRequestHandler<AWXConfirmPaymentIntentRequest, AWXConfirmPaymentIntentResponse>(name: "confirmPaymentIntent")
    let retrievePaymentIntent = MockRequestHandler<AWXRetrievePaymentIntentRequest, AWXGetPaymentIntentResponse>(name: "retrievePaymentIntent")
    let createPaymentConsent = MockRequestHandler<AWXCreatePaymentConsentRequest, AWXCreatePaymentConsentResponse>(name: "createPaymentConsent")
    let verifyPaymentConsent = MockRequestHandler<AWXVerifyPaymentConsentRequest, AWXVerifyPaymentConsentResponse>(name: "verifyPaymentConsent")
    let getPaymentMethodTypes = MockRequestHandler<AWXGetPaymentMethodTypesRequest, AWXGetPaymentMethodTypesResponse>(name: "getPaymentMethodTypes")
    let getPaymentMethodSchema = MockRequestHandler<AWXGetPaymentMethodTypeRequest, AWXGetPaymentMethodTypeResponse>(name: "getPaymentMethodSchema")
    let getPaymentConsents = MockRequestHandler<AWXGetPaymentConsentsRequest, AWXGetPaymentConsentsResponse>(name: "getPaymentConsents")
    let disablePaymentConsent = MockRequestHandler<AWXDisablePaymentConsentRequest, Void>(name: "disablePaymentConsent")
    let getAvailableBanks = MockRequestHandler<AWXGetAvailableBanksRequest, AWXGetAvailableBanksResponse>(name: "getAvailableBanks")

    package func confirmPaymentIntent(_ request: AWXConfirmPaymentIntentRequest) async throws -> AWXConfirmPaymentIntentResponse {
        try await confirmPaymentIntent.call(request)
    }

    package func retrievePaymentIntent(_ request: AWXRetrievePaymentIntentRequest) async throws -> AWXGetPaymentIntentResponse {
        try await retrievePaymentIntent.call(request)
    }

    package func createPaymentConsent(_ request: AWXCreatePaymentConsentRequest) async throws -> AWXCreatePaymentConsentResponse {
        try await createPaymentConsent.call(request)
    }

    package func verifyPaymentConsent(_ request: AWXVerifyPaymentConsentRequest) async throws -> AWXVerifyPaymentConsentResponse {
        try await verifyPaymentConsent.call(request)
    }

    package func getPaymentMethodTypes(_ request: AWXGetPaymentMethodTypesRequest) async throws -> AWXGetPaymentMethodTypesResponse {
        try await getPaymentMethodTypes.call(request)
    }

    package func getPaymentMethodSchema(_ request: AWXGetPaymentMethodTypeRequest) async throws -> AWXGetPaymentMethodTypeResponse {
        try await getPaymentMethodSchema.call(request)
    }

    package func getPaymentConsents(_ request: AWXGetPaymentConsentsRequest) async throws -> AWXGetPaymentConsentsResponse {
        try await getPaymentConsents.call(request)
    }

    package func disablePaymentConsent(_ request: AWXDisablePaymentConsentRequest) async throws {
        try await disablePaymentConsent.call(request)
    }

    package func getAvailableBanks(_ request: AWXGetAvailableBanksRequest) async throws -> AWXGetAvailableBanksResponse {
        try await getAvailableBanks.call(request)
    }
}
