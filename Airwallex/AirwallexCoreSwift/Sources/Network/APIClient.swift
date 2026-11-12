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

/// Describes how `APIClient` sends a request.
/// Requests that do not conform use `.clientSecret` and the payment host.
package protocol APIRequestDescribing {
    var credential: APICredential { get }
    var baseURL: APIBaseURL { get }
}

extension APIRequestDescribing {
    var baseURL: APIBaseURL { .payment }
}

/// Payment API used by `PaymentContext`. Each method sends one `AWXRequest` type.
public protocol APIClientProtocol: AnyObject {
    func confirmPaymentIntent(_ request: ConfirmPaymentRequest) async throws -> PaymentIntent
    func confirmCheckoutSession(_ request: ConfirmPaymentRequest) async throws -> ConfirmCheckoutResponse
    func retrievePaymentIntent(_ request: RetrievePaymentIntentRequest) async throws -> PaymentIntent
    func getPaymentMethodTypes(_ request: GetPaymentMethodTypesRequest) async throws -> PagedResponse<PaymentMethodTypeConfig>
    func getPaymentMethodSchema(_ request: GetPaymentMethodSchemaRequest) async throws -> GetPaymentMethodSchemaResponse
    func getPaymentConsents(_ request: GetPaymentConsentsRequest) async throws -> PagedResponse<PaymentConsent>
    func disablePaymentConsent(_ request: DisablePaymentConsentRequest) async throws
    func getAvailableBanks(_ request: GetAvailableBanksRequest) async throws -> PagedResponse<AvailableBank>
    func requestCheckoutSession() async throws -> CheckoutSessionResponse
    func retrieveCheckoutSession() async throws -> CheckoutSessionResponse
}

/// Sends `AWXRequest` values. `PaymentContext` creates this for a session.
package final class APIClient {
    private let baseURL: URL
    private let checkoutBaseURL: URL
    private let credentialProvider: (APICredential) -> String?
    private let onAPIError: ((AWXRequest, AWXAPIErrorResponse, URL?, Int, Error?) -> Void)?
    private let urlSession: URLSession

    /// Creates a client that sends payment requests to `baseURL` and checkout payer requests to `checkoutBaseURL`.
    /// `credential` is read at send time. `onAPIError` is called when the body parses as `AWXAPIErrorResponse`.
    package init(
        baseURL: URL,
        checkoutBaseURL: URL,
        credential: @escaping (APICredential) -> String?,
        onAPIError: ((AWXRequest, AWXAPIErrorResponse, URL?, Int, Error?) -> Void)? = nil,
        urlSessionConfiguration: URLSessionConfiguration = .default
    ) {
        self.baseURL = baseURL
        self.checkoutBaseURL = checkoutBaseURL
        self.credentialProvider = credential
        self.onAPIError = onAPIError
        self.urlSession = URLSession(configuration: urlSessionConfiguration)
        SDKLogger.info("Current connected domain:\(baseURL) checkout:\(checkoutBaseURL)")
    }

    /// Sends `request` and decodes a `.legacy` success body with `responseClass.parse`.
    package func send<Response: AWXResponse>(_ request: AWXRequest) async throws -> Response {
        let data = try await load(request)
        guard let responseType = request.responseClass() as? AWXResponse.Type,
              let response = responseType.parse(data) as? Response else {
            throw NSError(
                domain: AWXSDKErrorDomain,
                code: -1,
                userInfo: [
                    NSLocalizedDescriptionKey: "failed to parse response for \(request.path())"
                ]
            )
        }
        return response
    }

    /// Sends `request` and decodes a `.decodable` success body with `JSONDecoder`.
    func send<Response: Decodable>(
        _ request: AWXRequest,
        keyDecodingStrategy: JSONDecoder.KeyDecodingStrategy = .useDefaultKeys
    ) async throws -> Response {
        let data = try await load(request)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = keyDecodingStrategy
        return try decoder.decode(Response.self, from: data)
    }

    private func description(for request: AWXRequest) -> (any APIRequestDescribing)? {
        request as? any APIRequestDescribing
    }

    private func credential(for request: AWXRequest) -> APICredential {
        description(for: request)?.credential ?? .clientSecret
    }

    private func secret(for credential: APICredential) -> String? {
        credentialProvider(credential)
    }

    func makeURLRequest(for request: AWXRequest) throws -> URLRequest {
        guard let url = makeURL(for: request) else {
            throw NSError(
                domain: AWXSDKErrorDomain,
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Invalid request URL."]
            )
        }
        SDKLogger.info("URL request: \(url.absoluteString)   Class:\(type(of: request))")
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = request.method() == AWXHTTPMethodGET ? "GET" : "POST"
        for (key, value) in request.headers() {
            guard let field = key as? String else { continue }
            urlRequest.setValue("\(value)", forHTTPHeaderField: field)
        }
        switch credential(for: request) {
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
        urlRequest.setValue("Airwallex-iOS-SDK", forHTTPHeaderField: "User-Agent")
        // wpdebug
        urlRequest.setValue("ahoy=ace-1029", forHTTPHeaderField: "baggage")
        if request.method() == AWXHTTPMethodPOST,
           let parameters = request.parameters(),
           JSONSerialization.isValidJSONObject(parameters) {
            urlRequest.httpBody = try? JSONSerialization.data(withJSONObject: parameters, options: .prettyPrinted)
        }
        if let postData = request.postData() {
            urlRequest.httpBody = postData
        }
        return urlRequest
    }

    private func makeURL(for request: AWXRequest) -> URL? {
        let root = description(for: request)?.baseURL == .checkout ? checkoutBaseURL : baseURL
        guard let url = URL(string: request.path(), relativeTo: root)?.absoluteURL else {
            return nil
        }
        guard request.method() == AWXHTTPMethodGET,
              let parameters = request.parameters(),
              !parameters.isEmpty,
              var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url
        }
        components.queryItems = parameters.map { key, value in
            URLQueryItem(name: "\(key)", value: "\(value)")
        }
        return components.url
    }

    private func load(_ request: AWXRequest) async throws -> Data {
        let urlRequest = try makeURLRequest(for: request)
        let (data, response) = try await urlSession.data(for: urlRequest)
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
        if (200..<300).contains(statusCode) {
            return data
        }
        if let errorResponse = AWXResponse.parseError(data) as? AWXAPIErrorResponse {
            onAPIError?(request, errorResponse, urlRequest.url, statusCode, nil)
            throw errorResponse.error
        }
        throw NSError(
            domain: AWXSDKErrorDomain,
            code: statusCode,
            userInfo: [NSLocalizedDescriptionKey: "Couldn't parse response."]
        )
    }
}

extension APIClient: APIClientProtocol {
    public func confirmPaymentIntent(_ request: ConfirmPaymentRequest) async throws -> PaymentIntent {
        try await send(request, keyDecodingStrategy: .convertFromSnakeCase)
    }

    public func confirmCheckoutSession(_ request: ConfirmPaymentRequest) async throws -> ConfirmCheckoutResponse {
        try await send(request)
    }

    public func retrievePaymentIntent(_ request: RetrievePaymentIntentRequest) async throws -> PaymentIntent {
        try await send(request, keyDecodingStrategy: .convertFromSnakeCase)
    }

    public func getPaymentMethodTypes(_ request: GetPaymentMethodTypesRequest) async throws -> PagedResponse<PaymentMethodTypeConfig> {
        try await send(request, keyDecodingStrategy: .convertFromSnakeCase)
    }

    public func getPaymentMethodSchema(_ request: GetPaymentMethodSchemaRequest) async throws -> GetPaymentMethodSchemaResponse {
        try await send(request, keyDecodingStrategy: .convertFromSnakeCase)
    }

    public func getPaymentConsents(_ request: GetPaymentConsentsRequest) async throws -> PagedResponse<PaymentConsent> {
        try await send(request, keyDecodingStrategy: .convertFromSnakeCase)
    }

    public func disablePaymentConsent(_ request: DisablePaymentConsentRequest) async throws {
        let _: PaymentConsent = try await send(request, keyDecodingStrategy: .convertFromSnakeCase)
    }

    public func getAvailableBanks(_ request: GetAvailableBanksRequest) async throws -> PagedResponse<AvailableBank> {
        try await send(request, keyDecodingStrategy: .convertFromSnakeCase)
    }

    public func requestCheckoutSession() async throws -> CheckoutSessionResponse {
        try await send(RequestCheckoutSessionRequest())
    }

    public func retrieveCheckoutSession() async throws -> CheckoutSessionResponse {
        try await send(RetrieveCheckoutSessionRequest())
    }
}

package final class RequestCheckoutSessionRequest: AWXRequest, APIRequestDescribing {
    package var credential: APICredential { .checkoutToken }
    package var baseURL: APIBaseURL { .checkout }

    package override func path() -> String {
        "/api/v1/payer/checkout_sessions/request"
    }

    package override func method() -> AWXHTTPMethod {
        AWXHTTPMethodPOST
    }

    package override func responseClass() -> AnyClass? {
        nil
    }
}

package final class RetrieveCheckoutSessionRequest: AWXRequest, APIRequestDescribing {
    package var credential: APICredential { .checkoutToken }
    package var baseURL: APIBaseURL { .checkout }

    package override func path() -> String {
        "/api/v1/payer/checkout_sessions"
    }

    package override func method() -> AWXHTTPMethod {
        AWXHTTPMethodGET
    }

    package override func responseClass() -> AnyClass? {
        nil
    }
}

/// `GET /api/v1/pa/payment_intents/{id}`.
public final class RetrievePaymentIntentRequest: AWXRequest {
    /// Payment Intent unique identifier.
    public let intentId: String

    public init(intentId: String) {
        self.intentId = intentId
        super.init()
    }

    public override func path() -> String {
        "/api/v1/pa/payment_intents/\(intentId)"
    }

    public override func method() -> AWXHTTPMethod {
        AWXHTTPMethodGET
    }

    public override func responseClass() -> AnyClass? {
        nil
    }
}
