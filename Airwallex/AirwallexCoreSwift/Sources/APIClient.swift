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
#if canImport(AirwallexRisk)
import AirwallexRisk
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

    var riskEnvironment: AirwallexRiskEnvironment {
        switch self {
        case .demoMode:
            return .demo
        case .stagingMode:
            return .staging
        case .productionMode:
            return .production
        case .previewMode:
            return .preview
        }
    }
}

package enum RiskLauncher {
    private static var didStart = false

    static func startIfNeeded(mode: AirwallexSDKMode, clientSecret: String?) {
        guard !didStart else { return }
        didStart = true
        Risk.start(
            accountID: ClientSecret.accountID(from: clientSecret),
            with: AirwallexRiskConfiguration(
                environment: mode.riskEnvironment,
                tenant: .pa,
                bufferTimeInterval: 5
            )
        )
    }
}

package enum ClientSecret {
    static func accountID(from clientSecret: String?) -> String? {
        guard let clientSecret else { return nil }
        let segments = clientSecret.components(separatedBy: ".")
        guard segments.count > 1 else { return nil }
        guard let data = Data(base64NoPadding: segments[1]),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return json["account_id"] as? String
    }

    static func update(_ clientSecret: String?) {
        // TODO: Checkout sessions are org-level. The checkout token payload has org_id,
        // not account_id. AirwallexRisk and AirTracker still take an account id, so do
        // not bind them from checkoutToken until those SDKs support org-level identity.
        let accountID = accountID(from: clientSecret)
        Risk.set(accountID: accountID)
        AnalyticsLogger.shared().setAccountID(accountID)
    }
}

/// Which session secret a request sends in the `client-secret` header.
public enum APICredential: Sendable {
    case clientSecret
    case checkoutToken
}

/// Declares which session secret an `AWXRequest` sends.
/// Requests that do not conform use `.clientSecret`.
public protocol APICredentialProviding: AWXRequest {
    var credential: APICredential { get }
}

/// Payment API used by `PaymentContext`. Each method sends one `AWXRequest` type.
package protocol APIClientProtocol: AnyObject {
    func confirmPaymentIntent(_ request: AWXConfirmPaymentIntentRequest) async throws -> AWXConfirmPaymentIntentResponse
    func retrievePaymentIntent(_ request: AWXRetrievePaymentIntentRequest) async throws -> AWXGetPaymentIntentResponse
    func createPaymentConsent(_ request: AWXCreatePaymentConsentRequest) async throws -> AWXCreatePaymentConsentResponse
    func verifyPaymentConsent(_ request: AWXVerifyPaymentConsentRequest) async throws -> AWXVerifyPaymentConsentResponse
    func getPaymentMethodTypes(_ request: AWXGetPaymentMethodTypesRequest) async throws -> AWXGetPaymentMethodTypesResponse
    func getPaymentMethodSchema(_ request: AWXGetPaymentMethodTypeRequest) async throws -> AWXGetPaymentMethodTypeResponse
    func getPaymentConsents(_ request: AWXGetPaymentConsentsRequest) async throws -> AWXGetPaymentConsentsResponse
    func disablePaymentConsent(_ request: AWXDisablePaymentConsentRequest) async throws
    func getAvailableBanks(_ request: AWXGetAvailableBanksRequest) async throws -> AWXGetAvailableBanksResponse
}

/// Sends `AWXRequest` values using the host on a `Session` and the secret selected for each request.
public final class APIClient {
    private let session: Session?
    private let standaloneMode: AirwallexSDKMode
    private let standaloneBaseURL: URL?
    private let urlSession: URLSession

    /// Client secret used when this client was not created from a `Session`.
    /// Session-backed clients read `session.paymentIntent.clientSecret` at send time.
    public var clientSecret: String? {
        didSet {
            guard session == nil else { return }
            ClientSecret.update(clientSecret)
        }
    }

    /// Creates a client that reads the host and payment-intent secret from `session`.
    public init(session: Session) {
        self.session = session
        self.standaloneMode = session.mode
        self.standaloneBaseURL = nil
        self.clientSecret = nil
        self.urlSession = URLSession(configuration: .default)
        NSObject.logMesage("Current connected domain:\(resolvedBaseURL)")
        if session.paymentIntent?.clientSecret != nil {
            ClientSecret.update(session.paymentIntent?.clientSecret)
        }
    }

    /// Creates a client for calls that are not tied to a payment session, such as a customer client secret.
    public init(
        mode: AirwallexSDKMode,
        baseURL: URL? = nil,
        clientSecret: String? = nil,
        urlSessionConfiguration: URLSessionConfiguration? = nil
    ) {
        self.session = nil
        self.standaloneMode = mode
        self.standaloneBaseURL = baseURL
        self.clientSecret = clientSecret
        self.urlSession = Self.makeSession(configuration: urlSessionConfiguration)
        RiskLauncher.startIfNeeded(mode: mode, clientSecret: clientSecret)
        AnalyticsLogger.shared().initializeTracker(forMode: mode)
        NSObject.logMesage("Current connected domain:\(resolvedBaseURL)")
        if clientSecret != nil {
            ClientSecret.update(clientSecret)
        }
    }

    /// Sends `request` and decodes the success body with `responseClass.parse`.
    /// The `client-secret` value comes from `request.credential` when `request` conforms to `APICredentialProviding`, and from the payment-intent client secret otherwise.
    public func send(_ request: AWXRequest) async throws -> AWXResponse {
        let urlRequest = try makeURLRequest(for: request)
        let requestURL = urlRequest.url
        return try await withCheckedThrowingContinuation { continuation in
            let task = urlSession.dataTask(with: urlRequest) { data, response, error in
                let result = Self.parse(
                    request: request,
                    data: data,
                    response: response,
                    networkError: error,
                    requestURL: requestURL
                )
                continuation.resume(with: result)
            }
            task.resume()
        }
    }

    private var resolvedBaseURL: URL {
        if let session {
            return session.resolvedBaseURL
        }
        if let standaloneBaseURL {
            return standaloneBaseURL.appendingPathComponent("")
        }
        return standaloneMode.defaultBaseURL
    }

    private func credential(for request: AWXRequest) -> APICredential {
        (request as? any APICredentialProviding)?.credential ?? .clientSecret
    }

    private func secret(for credential: APICredential) -> String? {
        switch credential {
        case .clientSecret:
            if let secret = session?.paymentIntent?.clientSecret {
                return secret
            }
            return clientSecret
        case .checkoutToken:
            return session?.checkoutToken
        }
    }

    private static func makeSession(configuration: URLSessionConfiguration?) -> URLSession {
        URLSession(configuration: configuration ?? .default)
    }

    func makeURLRequest(for request: AWXRequest) throws -> URLRequest {
        guard let url = makeURL(for: request) else {
            throw NSError(
                domain: AWXSDKErrorDomain,
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Invalid request URL."]
            )
        }
        NSObject.logMesage("URL request: \(url.absoluteString)   Class:\(type(of: request))")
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
                NSObject.logMesage("Client secret is not set!")
            case .checkoutToken:
                NSObject.logMesage("Checkout token is not set!")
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
        guard let url = URL(string: request.path(), relativeTo: resolvedBaseURL)?.absoluteURL else {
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

    private static func parse(
        request: AWXRequest,
        data: Data?,
        response: URLResponse?,
        networkError: Error?,
        requestURL: URL?
    ) -> Result<AWXResponse, Error> {
        guard let data, let responseType = request.responseClass() as? AWXResponse.Type else {
            return .failure(networkError ?? emptyError)
        }
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
        if (200..<300).contains(statusCode) {
            let parsed = responseType.parse(data)
            if let networkError {
                return .failure(networkError)
            }
            return .success(parsed)
        }
        if let errorResponse = responseType.parseError(data) as? AWXAPIErrorResponse {
            AnalyticsLogger.shared().logError(
                withName: request.eventName(),
                additionalInfo: analyticsInfo(
                    for: errorResponse,
                    requestID: request.requestId,
                    url: requestURL,
                    statusCode: statusCode,
                    networkError: networkError
                )
            )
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

    /// Fields `logErrorWithName:url:response:additionalInfo:` adds before calling `logErrorWithName:additionalInfo:`.
    private static func analyticsInfo(
        for errorResponse: AWXAPIErrorResponse,
        requestID: String,
        url: URL?,
        statusCode: Int,
        networkError: Error?
    ) -> [String: Any] {
        let code = errorResponse.code.isEmpty ? String(statusCode) : errorResponse.code
        let message = errorResponse.message.isEmpty ? networkError?.localizedDescription : errorResponse.message
        var info: [String: Any] = [
            "request_id": requestID,
            "eventType": "pa_api_request",
            "code": code,
        ]
        if let absoluteString = url?.absoluteString, !absoluteString.isEmpty {
            info["url"] = absoluteString
        }
        if let message, !message.isEmpty {
            info["message"] = message
        }
        return info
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
    package func confirmPaymentIntent(_ request: AWXConfirmPaymentIntentRequest) async throws -> AWXConfirmPaymentIntentResponse {
        try await send(request, as: AWXConfirmPaymentIntentResponse.self)
    }

    package func retrievePaymentIntent(_ request: AWXRetrievePaymentIntentRequest) async throws -> AWXGetPaymentIntentResponse {
        try await send(request, as: AWXGetPaymentIntentResponse.self)
    }

    package func createPaymentConsent(_ request: AWXCreatePaymentConsentRequest) async throws -> AWXCreatePaymentConsentResponse {
        try await send(request, as: AWXCreatePaymentConsentResponse.self)
    }

    package func verifyPaymentConsent(_ request: AWXVerifyPaymentConsentRequest) async throws -> AWXVerifyPaymentConsentResponse {
        try await send(request, as: AWXVerifyPaymentConsentResponse.self)
    }

    package func getPaymentMethodTypes(_ request: AWXGetPaymentMethodTypesRequest) async throws -> AWXGetPaymentMethodTypesResponse {
        try await send(request, as: AWXGetPaymentMethodTypesResponse.self)
    }

    package func getPaymentMethodSchema(_ request: AWXGetPaymentMethodTypeRequest) async throws -> AWXGetPaymentMethodTypeResponse {
        try await send(request, as: AWXGetPaymentMethodTypeResponse.self)
    }

    package func getPaymentConsents(_ request: AWXGetPaymentConsentsRequest) async throws -> AWXGetPaymentConsentsResponse {
        try await send(request, as: AWXGetPaymentConsentsResponse.self)
    }

    package func disablePaymentConsent(_ request: AWXDisablePaymentConsentRequest) async throws {
        _ = try await send(request)
    }

    package func getAvailableBanks(_ request: AWXGetAvailableBanksRequest) async throws -> AWXGetAvailableBanksResponse {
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

private extension Data {
    init?(base64NoPadding string: String) {
        var encoded = string
        let remainder = encoded.count % 4
        if remainder > 0 {
            encoded += String(repeating: "=", count: 4 - remainder)
        }
        guard !encoded.isEmpty, let data = Data(base64Encoded: encoded) else {
            return nil
        }
        self = data
    }
}
