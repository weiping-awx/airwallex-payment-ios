//
//  APIClient.swift
//  AirwallexCore
//
//  Created by Weiping Li on 2026/9/28.
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

extension SDKMode {
    /// Payment API host for this environment.
    package var defaultBaseURL: URL {
        switch self {
        case .staging:
            return URL(string: URLStrings.hostForStaging)!
        case .production:
            return URL(string: URLStrings.hostForProduction)!
        case .preview:
            return URL(string: URLStrings.hostForPreview)!
        }
    }

    /// Checkout payer host for this environment.
    package var checkoutBaseURL: URL {
        switch self {
        case .staging:
            return URL(string: URLStrings.checkoutHostForStaging)!
        case .production:
            return URL(string: URLStrings.checkoutHostForProduction)!
        case .preview:
            return URL(string: URLStrings.checkoutHostForPreview)!
        }
    }
}

/// Which session secret a request sends.
package enum APICredential: Sendable {
    case clientSecret
    case checkoutToken
}

/// Host a request is resolved against.
package enum APIBaseURL: Sendable {
    case payment
    case checkout
}

/// Public `/api/v1/pa/*` payment APIs exposed via `PaymentContext.apiClient`.
public protocol APIClientProtocol: AnyObject {
    func retrievePaymentIntent(_ request: RetrievePaymentIntentRequest) async throws(AirwallexError) -> PaymentIntent
    func getPaymentMethodTypes(_ request: GetPaymentMethodTypesRequest) async throws(AirwallexError) -> PagedResponse<PaymentMethodTypeConfig>
    func getPaymentMethodSchema(_ request: GetPaymentMethodSchemaRequest) async throws(AirwallexError) -> GetPaymentMethodSchemaResponse
    func getAvailableBanks(_ request: GetAvailableBanksRequest) async throws(AirwallexError) -> PagedResponse<Bank>
    func getPaymentConsents(_ request: GetPaymentConsentsRequest) async throws(AirwallexError) -> PagedResponse<PaymentConsent>
    @discardableResult
    func disablePaymentConsent(_ request: DisablePaymentConsentRequest) async throws(AirwallexError) -> PaymentConsent
    func confirmPaymentIntent(_ request: ConfirmPaymentRequest) async throws(AirwallexError) -> PaymentIntent
}

/// Internal `/api/v1/payer/checkout_sessions/*` APIs used only by SDK modules.
package protocol InternalAPIClientProtocol: APIClientProtocol {
    func requestCheckoutSession() async throws(AirwallexError) -> CheckoutSessionResponse
    func retrieveCheckoutSession() async throws(AirwallexError) -> CheckoutSessionResponse
    func confirmCheckoutSession(_ request: ConfirmPaymentRequest) async throws(AirwallexError) -> ConfirmCheckoutResponse
}

/// Sends `APIRequest` values. `PaymentContext` creates this for a session.
package final class APIClient {
    private let baseURL: URL
    private let checkoutBaseURL: URL
    private let credentialProvider: (APICredential) -> String?
    private let urlSession: URLSession

    /// Creates a client that sends payment requests to `baseURL` and checkout payer requests to `checkoutBaseURL`.
    /// `credential` is read at send time.
    package init(
        baseURL: URL,
        checkoutBaseURL: URL,
        credential: @escaping (APICredential) -> String?,
        urlSessionConfiguration: URLSessionConfiguration = .default
    ) {
        self.baseURL = baseURL
        self.checkoutBaseURL = checkoutBaseURL
        self.credentialProvider = credential
        self.urlSession = URLSession(configuration: urlSessionConfiguration)
        SDKLogger.info("Current connected domain:\(baseURL) checkout:\(checkoutBaseURL)")
    }

    /// Sends `request` and decodes a success body with `JSONDecoder`.
    func send<Response: Decodable>(_ request: APIRequest) async throws(AirwallexError) -> Response {
        let data = try await load(request)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = request.keyDecodingStrategy
        do {
            return try decoder.decode(Response.self, from: data)
        } catch {
            throw AirwallexError(
                code: .decodingError,
                message: error.localizedDescription,
                additionalInfo: [.request: request.eventName],
                underlyingError: error
            )
        }
    }

    private func secret(for credential: APICredential) -> String? {
        credentialProvider(credential)
    }

    func makeURLRequest(for request: APIRequest) throws(AirwallexError) -> URLRequest {
        let url = try makeURL(for: request)
        SDKLogger.info("URL request: \(url.absoluteString)   Class:\(type(of: request))")
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = request.method.rawValue
        for (field, value) in request.headers {
            urlRequest.setValue(value, forHTTPHeaderField: field)
        }
        switch request.credential {
        case .clientSecret:
            if let secret = secret(for: .clientSecret) {
                urlRequest.setValue(secret, forHTTPHeaderField: "client-secret")
            } else {
                SDKLogger.error("Client secret is not set!")
            }
        case .checkoutToken:
            if let token = secret(for: .checkoutToken) {
                urlRequest.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            } else {
                SDKLogger.error("Checkout token is not set!")
            }
        }
        if request.method == .post, let httpBody = try request.encodedData() {
            urlRequest.httpBody = httpBody
        }
        return urlRequest
    }

    private func makeURL(for request: APIRequest) throws(AirwallexError) -> URL {
        let root = request.baseURL == .checkout ? checkoutBaseURL : baseURL
        guard let url = URL(string: request.path, relativeTo: root)?.absoluteURL else {
            throw invalidURLError(for: request)
        }
        guard request.method == .get,
              let items = try request.queryItems(),
              !items.isEmpty,
              var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url
        }
        components.queryItems = items
        guard let queryURL = components.url else {
            throw invalidURLError(for: request)
        }
        return queryURL
    }

    private func invalidURLError(
        for request: APIRequest,
        file: String = #fileID,
        function: String = #function,
        line: Int = #line
    ) -> AirwallexError {
        AirwallexError(
            code: .encodingError,
            message: "Invalid request URL.",
            additionalInfo: [.request: request.eventName],
            file: file,
            function: function,
            line: line
        )
    }

    private func load(_ request: APIRequest) async throws(AirwallexError) -> Data {
        let urlRequest = try makeURLRequest(for: request)
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await urlSession.data(for: urlRequest)
        } catch {
            throw AirwallexError(
                code: .networkError,
                message: error.localizedDescription,
                additionalInfo: [.request: request.eventName],
                underlyingError: error
            )
        }
        let httpResponse = response as? HTTPURLResponse
        let statusCode = httpResponse?.statusCode ?? -1
        if (200..<300).contains(statusCode) {
            return data
        }
        let errorResponse = (try? JSONDecoder().decode(APIErrorResponse.self, from: data)) ?? APIErrorResponse()
        let apiCode = errorResponse.code.flatMap { $0.isEmpty ? nil : $0 }
        let apiMessage = errorResponse.message.flatMap { $0.isEmpty ? nil : $0 }
        let message = apiMessage ?? apiCode ?? "Request failed with HTTP status \(statusCode)."
        throw AirwallexError(
            code: .apiError,
            message: message,
            apiDetails: AirwallexError.APIDetails(
                requestName: request.eventName,
                statusCode: statusCode,
                code: apiCode,
                message: apiMessage,
                requestId: (request as? any IdentifiableRequest)?.requestId,
                traceId: httpResponse?.value(forHTTPHeaderField: "x-b3-traceid"),
                url: httpResponse?.url
            )
        )
    }
}

extension APIClient: InternalAPIClientProtocol {

    public func retrievePaymentIntent(_ request: RetrievePaymentIntentRequest) async throws(AirwallexError) -> PaymentIntent {
        try await send(request)
    }

    public func getPaymentConsents(_ request: GetPaymentConsentsRequest) async throws(AirwallexError) -> PagedResponse<PaymentConsent> {
        try await send(request)
    }

    public func getPaymentMethodTypes(_ request: GetPaymentMethodTypesRequest) async throws(AirwallexError) -> PagedResponse<PaymentMethodTypeConfig> {
        try await send(request)
    }

    public func getPaymentMethodSchema(_ request: GetPaymentMethodSchemaRequest) async throws(AirwallexError) -> GetPaymentMethodSchemaResponse {
        try await send(request)
    }

    public func getAvailableBanks(_ request: GetAvailableBanksRequest) async throws(AirwallexError) -> PagedResponse<Bank> {
        try await send(request)
    }

    @discardableResult
    public func disablePaymentConsent(_ request: DisablePaymentConsentRequest) async throws(AirwallexError) -> PaymentConsent {
        try await send(request)
    }

    public func confirmPaymentIntent(_ request: ConfirmPaymentRequest) async throws(AirwallexError) -> PaymentIntent {
        try await send(request)
    }

    // Checkout Session payer APIs
    package func requestCheckoutSession() async throws(AirwallexError) -> CheckoutSessionResponse {
        try await send(RequestCheckoutSessionRequest())
    }

    package func retrieveCheckoutSession() async throws(AirwallexError) -> CheckoutSessionResponse {
        try await send(RetrieveCheckoutSessionRequest())
    }

    package func confirmCheckoutSession(_ request: ConfirmPaymentRequest) async throws(AirwallexError) -> ConfirmCheckoutResponse {
        try await send(request)
    }
}
