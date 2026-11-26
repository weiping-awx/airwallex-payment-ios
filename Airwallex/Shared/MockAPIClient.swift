//
//  MockAPIClient.swift
//  Airwallex
//
//  Created by Weiping Li on 2026/9/29.
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCore
import Foundation

final class MockRequestHandler<Request, Response> {
    private(set) var requests: [Request] = []
    var handler: (Request) async throws -> Response

    init(name: String) {
        handler = { _ in throw MockAPIClient.unexpectedRequest(name) }
    }

    func call(_ request: Request) async throws(AirwallexError) -> Response {
        requests.append(request)
        do {
            return try await handler(request)
        } catch let error as AirwallexError {
            throw error
        } catch {
            throw AirwallexError(
                code: .networkError,
                message: error.localizedDescription,
                underlyingError: error
            )
        }
    }
}

package final class MockAPIClient: InternalAPIClientProtocol {
    package static func unexpectedRequest(_ name: String) -> AirwallexError {
        AirwallexError(
            code: .internalError,
            message: "Unexpected \(name) request."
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

    public func confirmPaymentIntent(_ request: ConfirmPaymentRequest) async throws(AirwallexError) -> PaymentIntent {
        try await confirmPaymentIntent.call(request)
    }

    public func retrievePaymentIntent(_ request: RetrievePaymentIntentRequest) async throws(AirwallexError) -> PaymentIntent {
        try await retrievePaymentIntent.call(request)
    }

    public func getPaymentMethodTypes(_ request: GetPaymentMethodTypesRequest) async throws(AirwallexError) -> PagedResponse<PaymentMethodTypeConfig> {
        try await getPaymentMethodTypes.call(request)
    }

    public func getPaymentMethodSchema(_ request: GetPaymentMethodSchemaRequest) async throws(AirwallexError) -> GetPaymentMethodSchemaResponse {
        try await getPaymentMethodSchema.call(request)
    }

    public func getPaymentConsents(_ request: GetPaymentConsentsRequest) async throws(AirwallexError) -> PagedResponse<PaymentConsent> {
        try await getPaymentConsents.call(request)
    }

    @discardableResult
    public func disablePaymentConsent(_ request: DisablePaymentConsentRequest) async throws(AirwallexError) -> PaymentConsent {
        try await disablePaymentConsent.call(request)
    }

    public func getAvailableBanks(_ request: GetAvailableBanksRequest) async throws(AirwallexError) -> PagedResponse<Bank> {
        try await getAvailableBanks.call(request)
    }

    package func requestCheckoutSession() async throws(AirwallexError) -> CheckoutSessionResponse {
        try await checkoutSessionRequest.call("")
    }

    package func retrieveCheckoutSession() async throws(AirwallexError) -> CheckoutSessionResponse {
        try await checkoutSessionRetrieve.call("")
    }

    package func confirmCheckoutSession(_ request: ConfirmPaymentRequest) async throws(AirwallexError) -> ConfirmCheckoutResponse {
        try await confirmCheckoutSession.call(request)
    }
}
