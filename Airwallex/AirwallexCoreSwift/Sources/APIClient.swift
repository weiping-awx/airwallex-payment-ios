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
    /// Default PA API host for this environment.
    public var defaultBaseURL: URL {
        switch self {
        case .demo:
            return URL(string: URLStrings.hostForDemo)!
        case .staging:
            return URL(string: URLStrings.hostForStaging)!
        case .production:
            return URL(string: URLStrings.hostForProduction)!
        case .preview:
            return URL(string: URLStrings.hostForPreview)!
        }
    }

    /// Checkout payer host for this environment.
    public var checkoutBaseURL: URL {
        switch self {
        case .demo:
            return URL(string: URLStrings.checkoutHostForDemo)!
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

/// How a successful response body is decoded.
package enum APIDecoding: Sendable {
    case legacy
    case decodable
}

/// Describes how `APIClient` sends a request and decodes its success body.
/// Requests that do not conform use `.clientSecret`, the PA host, and `AWXResponse.parse`.
package protocol APIRequestDescribing: AWXRequest {
    var credential: APICredential { get }
    var baseURL: APIBaseURL { get }
    var decoding: APIDecoding { get }
}

extension APIRequestDescribing {
    var baseURL: APIBaseURL { .payment }
    var decoding: APIDecoding { .legacy }
}

/// Payment API used by `PaymentContext`. Each method sends one `AWXRequest` type.
public protocol APIClientProtocol: AnyObject {
    func confirmPaymentIntent(_ request: AWXConfirmPaymentIntentRequest) async throws -> AWXConfirmPaymentIntentResponse
    func retrievePaymentIntent(_ request: AWXRetrievePaymentIntentRequest) async throws -> AWXGetPaymentIntentResponse
    func getPaymentMethodTypes(_ request: AWXGetPaymentMethodTypesRequest) async throws -> AWXGetPaymentMethodTypesResponse
    func getPaymentMethodSchema(_ request: AWXGetPaymentMethodTypeRequest) async throws -> AWXGetPaymentMethodTypeResponse
    func getPaymentConsents(_ request: AWXGetPaymentConsentsRequest) async throws -> AWXGetPaymentConsentsResponse
    func disablePaymentConsent(_ request: AWXDisablePaymentConsentRequest) async throws
    func getAvailableBanks(_ request: AWXGetAvailableBanksRequest) async throws -> AWXGetAvailableBanksResponse
}

/// Checkout payer calls. Separate from `APIClientProtocol` because the response type is package-visible.
package protocol CheckoutSessionRequesting: APIClientProtocol {
    func requestCheckoutSession(checkoutToken: String) async throws -> RequestCheckoutResponse
}

/// Sends `AWXRequest` values. `PaymentContext` creates this for a session.
package final class APIClient {
    private let baseURL: URL
    private let checkoutBaseURL: URL
    private let credentialProvider: (APICredential) -> String?
    private let onAPIError: ((AWXRequest, AWXAPIErrorResponse, URL?, Int, Error?) -> Void)?
    private let urlSession: URLSession

    /// Creates a client that sends PA requests to `baseURL` and checkout payer requests to `checkoutBaseURL`.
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
    func send<Response: Decodable>(_ request: AWXRequest) async throws -> Response {
        let data = try await load(request)
        return try JSONDecoder().decode(Response.self, from: data)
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
        let requestURL = urlRequest.url
        let onAPIError = onAPIError
        return try await withCheckedThrowingContinuation { continuation in
            let task = urlSession.dataTask(with: urlRequest) { data, response, error in
                let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
                if let data, (200..<300).contains(statusCode) {
                    if let error {
                        continuation.resume(throwing: error)
                    } else {
                        continuation.resume(returning: data)
                    }
                    return
                }
                if let data, let errorResponse = AWXResponse.parseError(data) as? AWXAPIErrorResponse {
                    onAPIError?(request, errorResponse, requestURL, statusCode, error)
                    continuation.resume(throwing: errorResponse.error)
                    return
                }
                if let error, data == nil {
                    continuation.resume(throwing: error)
                    return
                }
                continuation.resume(throwing: NSError(
                    domain: AWXSDKErrorDomain,
                    code: statusCode,
                    userInfo: [NSLocalizedDescriptionKey: "Couldn't parse response."]
                ))
            }
            task.resume()
        }
    }
}

extension APIClient: APIClientProtocol, CheckoutSessionRequesting {
    public func confirmPaymentIntent(_ request: AWXConfirmPaymentIntentRequest) async throws -> AWXConfirmPaymentIntentResponse {
        try await send(request)
    }

    public func retrievePaymentIntent(_ request: AWXRetrievePaymentIntentRequest) async throws -> AWXGetPaymentIntentResponse {
        try await send(request)
    }

    public func getPaymentMethodTypes(_ request: AWXGetPaymentMethodTypesRequest) async throws -> AWXGetPaymentMethodTypesResponse {
        try await send(request)
    }

    public func getPaymentMethodSchema(_ request: AWXGetPaymentMethodTypeRequest) async throws -> AWXGetPaymentMethodTypeResponse {
        try await send(request)
    }

    public func getPaymentConsents(_ request: AWXGetPaymentConsentsRequest) async throws -> AWXGetPaymentConsentsResponse {
        try await send(request)
    }

    public func disablePaymentConsent(_ request: AWXDisablePaymentConsentRequest) async throws {
        let _: AWXDisablePaymentConsentResponse = try await send(request)
    }

    public func getAvailableBanks(_ request: AWXGetAvailableBanksRequest) async throws -> AWXGetAvailableBanksResponse {
        try await send(request)
    }

    package func requestCheckoutSession(checkoutToken _: String) async throws -> RequestCheckoutResponse {
        try await send(RequestCheckoutSessionRequest())
    }
}

package final class RequestCheckoutSessionRequest: AWXRequest, APIRequestDescribing {
    package var credential: APICredential { .checkoutToken }
    package var baseURL: APIBaseURL { .checkout }
    package var decoding: APIDecoding { .decodable }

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
