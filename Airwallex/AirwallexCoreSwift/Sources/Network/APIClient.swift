//
//  APIClient.swift
//  AirwallexCoreSwift
//
//  Created by Weiping Li on 2026/9/28.
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
@preconcurrency import AirwallexCore
#endif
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

/// Payment API used by `PaymentContext`. Each method sends one `APIRequest` type.
public protocol APIClientProtocol: AnyObject {
    func confirmPaymentIntent(_ request: ConfirmPaymentRequest) async throws -> PaymentIntent
    func confirmCheckoutSession(_ request: ConfirmPaymentRequest) async throws -> ConfirmCheckoutResponse
    func retrievePaymentIntent(_ request: RetrievePaymentIntentRequest) async throws -> PaymentIntent
    func getPaymentMethodTypes(_ request: GetPaymentMethodTypesRequest) async throws -> PagedResponse<PaymentMethodTypeConfig>
    func getPaymentMethodSchema(_ request: GetPaymentMethodSchemaRequest) async throws -> GetPaymentMethodSchemaResponse
    func getPaymentConsents(_ request: GetPaymentConsentsRequest) async throws -> PagedResponse<PaymentConsent>
    @discardableResult
    func disablePaymentConsent(_ request: DisablePaymentConsentRequest) async throws -> PaymentConsent
    func getAvailableBanks(_ request: GetAvailableBanksRequest) async throws -> PagedResponse<Bank>
    func requestCheckoutSession() async throws -> CheckoutSessionResponse
    func retrieveCheckoutSession() async throws -> CheckoutSessionResponse
}

/// Sends `APIRequest` values. `PaymentContext` creates this for a session.
package final class APIClient {
    private let baseURL: URL
    private let checkoutBaseURL: URL
    private let credentialProvider: (APICredential) -> String?
    private let onAPIError: ((APIRequest, APIErrorResponse, HTTPURLResponse?, Error?) -> Void)?
    private let urlSession: URLSession

    /// Creates a client that sends payment requests to `baseURL` and checkout payer requests to `checkoutBaseURL`.
    /// `credential` is read at send time. `onAPIError` is called when the body parses as `APIErrorResponse`.
    package init(
        baseURL: URL,
        checkoutBaseURL: URL,
        credential: @escaping (APICredential) -> String?,
        onAPIError: ((APIRequest, APIErrorResponse, HTTPURLResponse?, Error?) -> Void)? = nil,
        urlSessionConfiguration: URLSessionConfiguration = .default
    ) {
        self.baseURL = baseURL
        self.checkoutBaseURL = checkoutBaseURL
        self.credentialProvider = credential
        self.onAPIError = onAPIError
        self.urlSession = URLSession(configuration: urlSessionConfiguration)
        SDKLogger.info("Current connected domain:\(baseURL) checkout:\(checkoutBaseURL)")
    }

    /// Sends `request` and decodes a success body with `JSONDecoder`.
    func send<Response: Decodable>(_ request: APIRequest) async throws -> Response {
        let data = try await load(request)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = request.keyDecodingStrategy
        return try decoder.decode(Response.self, from: data)
    }

    private func secret(for credential: APICredential) -> String? {
        credentialProvider(credential)
    }

    func makeURLRequest(for request: APIRequest) throws -> URLRequest {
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

    private func makeURL(for request: APIRequest) throws -> URL {
        let root = request.baseURL == .checkout ? checkoutBaseURL : baseURL
        guard let url = URL(string: request.path, relativeTo: root)?.absoluteURL else {
            throw requestError("Invalid request URL.")
        }
        guard request.method == .get,
              let items = try request.queryItems(),
              !items.isEmpty,
              var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url
        }
        components.queryItems = items
        guard let queryURL = components.url else {
            throw requestError("Invalid request URL.")
        }
        return queryURL
    }

    private func requestError(_ message: String) -> NSError {
        NSError(
            domain: AWXSDKErrorDomain,
            code: AWXSDKErrorCode.internalError.rawValue,
            userInfo: [NSLocalizedDescriptionKey: message]
        )
    }

    private func load(_ request: APIRequest) async throws -> Data {
        let urlRequest = try makeURLRequest(for: request)
        let (data, response) = try await urlSession.data(for: urlRequest)
        let httpResponse = response as? HTTPURLResponse
        let statusCode = httpResponse?.statusCode ?? -1
        if (200..<300).contains(statusCode) {
            return data
        }
        if let errorResponse = try? JSONDecoder().decode(APIErrorResponse.self, from: data) {
            onAPIError?(request, errorResponse, httpResponse, nil)
            throw errorResponse.error
        }
        throw requestError("Couldn't parse response.")
    }
}

extension APIClient: APIClientProtocol {
    public func confirmPaymentIntent(_ request: ConfirmPaymentRequest) async throws -> PaymentIntent {
        try await send(request)
    }

    public func confirmCheckoutSession(_ request: ConfirmPaymentRequest) async throws -> ConfirmCheckoutResponse {
        try await send(request)
    }

    public func retrievePaymentIntent(_ request: RetrievePaymentIntentRequest) async throws -> PaymentIntent {
        try await send(request)
    }

    public func getPaymentMethodTypes(_ request: GetPaymentMethodTypesRequest) async throws -> PagedResponse<PaymentMethodTypeConfig> {
        try await send(request)
    }

    public func getPaymentMethodSchema(_ request: GetPaymentMethodSchemaRequest) async throws -> GetPaymentMethodSchemaResponse {
        try await send(request)
    }

    public func getPaymentConsents(_ request: GetPaymentConsentsRequest) async throws -> PagedResponse<PaymentConsent> {
        try await send(request)
    }

    @discardableResult
    public func disablePaymentConsent(_ request: DisablePaymentConsentRequest) async throws -> PaymentConsent {
        try await send(request)
    }

    public func getAvailableBanks(_ request: GetAvailableBanksRequest) async throws -> PagedResponse<Bank> {
        try await send(request)
    }

    public func requestCheckoutSession() async throws -> CheckoutSessionResponse {
        try await send(RequestCheckoutSessionRequest())
    }

    public func retrieveCheckoutSession() async throws -> CheckoutSessionResponse {
        try await send(RetrieveCheckoutSessionRequest())
    }
}
