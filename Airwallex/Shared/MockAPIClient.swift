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

    let confirmPaymentIntent = MockRequestHandler<ConfirmPaymentRequest, PaymentIntent>(name: "confirmPaymentIntent")
    let retrievePaymentIntent = MockRequestHandler<RetrievePaymentIntentRequest, PaymentIntent>(name: "retrievePaymentIntent")
    let getPaymentMethodTypes = MockRequestHandler<GetPaymentMethodTypesRequest, PagedResponse<PaymentMethodTypeConfig>>(name: "getPaymentMethodTypes")
    let getPaymentMethodSchema = MockRequestHandler<GetPaymentMethodSchemaRequest, GetPaymentMethodSchemaResponse>(name: "getPaymentMethodSchema")
    let getPaymentConsents = MockRequestHandler<GetPaymentConsentsRequest, PagedResponse<PaymentConsent>>(name: "getPaymentConsents")
    let disablePaymentConsent = MockRequestHandler<DisablePaymentConsentRequest, PaymentConsent>(name: "disablePaymentConsent")
    let getAvailableBanks = MockRequestHandler<GetAvailableBanksRequest, PagedResponse<Bank>>(name: "getAvailableBanks")
    let checkoutSessionRequest = MockRequestHandler<String, CheckoutSessionResponse>(name: "requestCheckoutSession")
    let checkoutSessionRetrieve = MockRequestHandler<String, CheckoutSessionResponse>(name: "retrieveCheckoutSession")
    let confirmCheckoutSession = MockRequestHandler<ConfirmPaymentRequest, ConfirmCheckoutResponse>(name: "confirmCheckoutSession")

    public func confirmPaymentIntent(_ request: ConfirmPaymentRequest) async throws -> PaymentIntent {
        try await confirmPaymentIntent.call(request)
    }

    public func retrievePaymentIntent(_ request: RetrievePaymentIntentRequest) async throws -> PaymentIntent {
        try await retrievePaymentIntent.call(request)
    }

    public func getPaymentMethodTypes(_ request: GetPaymentMethodTypesRequest) async throws -> PagedResponse<PaymentMethodTypeConfig> {
        try await getPaymentMethodTypes.call(request)
    }

    public func getPaymentMethodSchema(_ request: GetPaymentMethodSchemaRequest) async throws -> GetPaymentMethodSchemaResponse {
        try await getPaymentMethodSchema.call(request)
    }

    public func getPaymentConsents(_ request: GetPaymentConsentsRequest) async throws -> PagedResponse<PaymentConsent> {
        try await getPaymentConsents.call(request)
    }

    @discardableResult
    public func disablePaymentConsent(_ request: DisablePaymentConsentRequest) async throws -> PaymentConsent {
        try await disablePaymentConsent.call(request)
    }

    public func getAvailableBanks(_ request: GetAvailableBanksRequest) async throws -> PagedResponse<Bank> {
        try await getAvailableBanks.call(request)
    }

    public func requestCheckoutSession() async throws -> CheckoutSessionResponse {
        try await checkoutSessionRequest.call("")
    }

    public func retrieveCheckoutSession() async throws -> CheckoutSessionResponse {
        try await checkoutSessionRetrieve.call("")
    }

    public func confirmCheckoutSession(_ request: ConfirmPaymentRequest) async throws -> ConfirmCheckoutResponse {
        try await confirmCheckoutSession.call(request)
    }
}
