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

extension AirwallexSDKMode {
    /// Default PA API host for this environment.
    public var defaultBaseURL: URL {
        switch self {
        case .demoMode:
            return URL(string: "https://api-demo.airwallex.com/")!
        case .stagingMode:
            return URL(string: "https://api-staging.airwallex.com/")!
        case .productionMode:
            return URL(string: "https://api.airwallex.com/")!
        case .previewMode:
            return URL(string: "https://api.sandbox.airwallex.com/")!
        }
    }
}

/// Which session secret a request sends in the `client-secret` header.
package enum APICredential: Sendable {
    case clientSecret
    case checkoutToken
}

/// Declares which session secret an `AWXRequest` sends.
/// Requests that do not conform use `.clientSecret`.
package protocol APICredentialProviding: AWXRequest {
    var credential: APICredential { get }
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

/// Sends `AWXRequest` values. `PaymentContext` creates this for a session.
package final class APIClient {
    private let baseURL: URL
    private let credentialProvider: (APICredential) -> String?
    private let onAPIError: ((AWXRequest, AWXAPIErrorResponse, URL?, Int, Error?) -> Void)?
    private let urlSession: URLSession

    /// Creates a client that sends requests to `baseURL`.
    /// `credential` is read at send time. `onAPIError` is called when the body parses as `AWXAPIErrorResponse`.
    package init(
        baseURL: URL,
        credential: @escaping (APICredential) -> String?,
        onAPIError: ((AWXRequest, AWXAPIErrorResponse, URL?, Int, Error?) -> Void)? = nil,
        urlSessionConfiguration: URLSessionConfiguration = .default
    ) {
        self.baseURL = baseURL
        self.credentialProvider = credential
        self.onAPIError = onAPIError
        self.urlSession = URLSession(configuration: urlSessionConfiguration)
        SDKLogger.info("Current connected domain:\(baseURL)")
    }

    /// Sends `request` and decodes the success body with `responseClass.parse`.
    /// The `client-secret` value comes from `request.credential` when `request` conforms to `APICredentialProviding`, and from the payment-intent client secret otherwise.
    package func send(_ request: AWXRequest) async throws -> AWXResponse {
        let urlRequest = try makeURLRequest(for: request)
        let requestURL = urlRequest.url
        let onAPIError = onAPIError
        return try await withCheckedThrowingContinuation { continuation in
            let task = urlSession.dataTask(with: urlRequest) { data, response, error in
                let result = Self.parse(
                    request: request,
                    payload: ResponsePayload(
                        data: data,
                        response: response,
                        networkError: error,
                        url: requestURL
                    ),
                    onAPIError: onAPIError
                )
                continuation.resume(with: result)
            }
            task.resume()
        }
    }

    private func credential(for request: AWXRequest) -> APICredential {
        (request as? any APICredentialProviding)?.credential ?? .clientSecret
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
        let credential = credential(for: request)
        if let secret = secret(for: credential) {
            urlRequest.setValue(secret, forHTTPHeaderField: "client-secret")
        } else {
            switch credential {
            case .clientSecret:
                SDKLogger.error("Client secret is not set!")
            case .checkoutToken:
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
        guard let url = URL(string: request.path(), relativeTo: baseURL)?.absoluteURL else {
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

    private struct ResponsePayload {
        let data: Data?
        let response: URLResponse?
        let networkError: Error?
        let url: URL?
    }

    private static func parse(
        request: AWXRequest,
        payload: ResponsePayload,
        onAPIError: ((AWXRequest, AWXAPIErrorResponse, URL?, Int, Error?) -> Void)?
    ) -> Result<AWXResponse, Error> {
        guard let data = payload.data, let responseType = request.responseClass() as? AWXResponse.Type else {
            return .failure(payload.networkError ?? Self.emptyError)
        }
        let statusCode = (payload.response as? HTTPURLResponse)?.statusCode ?? -1
        if (200..<300).contains(statusCode) {
            let parsed = responseType.parse(data)
            if let networkError = payload.networkError {
                return .failure(networkError)
            }
            return .success(parsed)
        }
        if let errorResponse = responseType.parseError(data) as? AWXAPIErrorResponse {
            onAPIError?(request, errorResponse, payload.url, statusCode, payload.networkError)
            return .failure(errorResponse.error)
        }
        return .failure(
            NSError(
                domain: AWXSDKErrorDomain,
                code: statusCode,
                userInfo: [NSLocalizedDescriptionKey: "Couldn't parse response."]
            )
        )
    }

    private static var emptyError: NSError {
        NSError(
            domain: AWXSDKErrorDomain,
            code: -1,
            userInfo: [NSLocalizedDescriptionKey: "Empty response."]
        )
    }
}

extension APIClient: APIClientProtocol {
    public func confirmPaymentIntent(_ request: AWXConfirmPaymentIntentRequest) async throws -> AWXConfirmPaymentIntentResponse {
        try await send(request, as: AWXConfirmPaymentIntentResponse.self)
    }

    public func retrievePaymentIntent(_ request: AWXRetrievePaymentIntentRequest) async throws -> AWXGetPaymentIntentResponse {
        try await send(request, as: AWXGetPaymentIntentResponse.self)
    }

    public func getPaymentMethodTypes(_ request: AWXGetPaymentMethodTypesRequest) async throws -> AWXGetPaymentMethodTypesResponse {
        try await send(request, as: AWXGetPaymentMethodTypesResponse.self)
    }

    public func getPaymentMethodSchema(_ request: AWXGetPaymentMethodTypeRequest) async throws -> AWXGetPaymentMethodTypeResponse {
        try await send(request, as: AWXGetPaymentMethodTypeResponse.self)
    }

    public func getPaymentConsents(_ request: AWXGetPaymentConsentsRequest) async throws -> AWXGetPaymentConsentsResponse {
        try await send(request, as: AWXGetPaymentConsentsResponse.self)
    }

    public func disablePaymentConsent(_ request: AWXDisablePaymentConsentRequest) async throws {
        _ = try await send(request)
    }

    public func getAvailableBanks(_ request: AWXGetAvailableBanksRequest) async throws -> AWXGetAvailableBanksResponse {
        try await send(request, as: AWXGetAvailableBanksResponse.self)
    }

    private func send<Response: AWXResponse>(_ request: AWXRequest, as _: Response.Type) async throws -> Response {
        guard let response = try await send(request) as? Response else {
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
}
