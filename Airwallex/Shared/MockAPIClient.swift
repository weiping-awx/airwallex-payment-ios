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

    let confirmPaymentIntent = MockRequestHandler<ConfirmPaymentRequest, AWXConfirmPaymentIntentResponse>(name: "confirmPaymentIntent")
    let retrievePaymentIntent = MockRequestHandler<AWXRetrievePaymentIntentRequest, AWXGetPaymentIntentResponse>(name: "retrievePaymentIntent")
    let getPaymentMethodTypes = MockRequestHandler<AWXGetPaymentMethodTypesRequest, AWXGetPaymentMethodTypesResponse>(name: "getPaymentMethodTypes")
    let getPaymentMethodSchema = MockRequestHandler<AWXGetPaymentMethodTypeRequest, AWXGetPaymentMethodTypeResponse>(name: "getPaymentMethodSchema")
    let getPaymentConsents = MockRequestHandler<AWXGetPaymentConsentsRequest, AWXGetPaymentConsentsResponse>(name: "getPaymentConsents")
    let disablePaymentConsent = MockRequestHandler<AWXDisablePaymentConsentRequest, Void>(name: "disablePaymentConsent")
    let getAvailableBanks = MockRequestHandler<AWXGetAvailableBanksRequest, AWXGetAvailableBanksResponse>(name: "getAvailableBanks")
    let checkoutSessionRequest = MockRequestHandler<String, CheckoutSessionResponse>(name: "requestCheckoutSession")
    let confirmCheckoutSession = MockRequestHandler<ConfirmPaymentRequest, ConfirmCheckoutResponse>(name: "confirmCheckoutSession")

    public func confirmPaymentIntent(_ request: ConfirmPaymentRequest) async throws -> AWXConfirmPaymentIntentResponse {
        try await confirmPaymentIntent.call(request)
    }

    public func retrievePaymentIntent(_ request: AWXRetrievePaymentIntentRequest) async throws -> AWXGetPaymentIntentResponse {
        try await retrievePaymentIntent.call(request)
    }

    public func getPaymentMethodTypes(_ request: AWXGetPaymentMethodTypesRequest) async throws -> AWXGetPaymentMethodTypesResponse {
        try await getPaymentMethodTypes.call(request)
    }

    public func getPaymentMethodSchema(_ request: AWXGetPaymentMethodTypeRequest) async throws -> AWXGetPaymentMethodTypeResponse {
        try await getPaymentMethodSchema.call(request)
    }

    public func getPaymentConsents(_ request: AWXGetPaymentConsentsRequest) async throws -> AWXGetPaymentConsentsResponse {
        try await getPaymentConsents.call(request)
    }

    public func disablePaymentConsent(_ request: AWXDisablePaymentConsentRequest) async throws {
        try await disablePaymentConsent.call(request)
    }

    public func getAvailableBanks(_ request: AWXGetAvailableBanksRequest) async throws -> AWXGetAvailableBanksResponse {
        try await getAvailableBanks.call(request)
    }

    public func requestCheckoutSession() async throws -> CheckoutSessionResponse {
        try await checkoutSessionRequest.call("")
    }

    public func confirmCheckoutSession(_ request: ConfirmPaymentRequest) async throws -> ConfirmCheckoutResponse {
        try await confirmCheckoutSession.call(request)
    }
}
