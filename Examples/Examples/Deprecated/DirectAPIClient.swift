//
//  DirectAPIClient.swift
//  Examples
//
//  Created by Hector.Huang on 2024/9/10.
//  Copyright © 2024 Airwallex. All rights reserved.
//

import Airwallex
import Foundation

/// Example-only API client that authenticates and calls Airwallex public APIs directly from the app.
///
/// - Important: Do not store API credentials (`apiKey`, `clientID`) or call Airwallex public APIs
///   directly from a production client app. In a real-world integration, your mobile app should
///   communicate with your own backend server, which securely handles authentication and creates
///   or retrieves resources (such as customers, payment intents, and client secrets) on your behalf.
class DirectAPIClient: MerchantAPIClient {
    private actor TokenCache {
        private var cacheKey: String?
        private var token: String?

        func token(for key: String) -> String? {
            guard cacheKey == key else { return nil }
            return token
        }

        func store(_ token: String, for key: String) {
            cacheKey = key
            self.token = token
        }

        func invalidate() {
            cacheKey = nil
            token = nil
        }
    }

    private static let tokenCache = TokenCache()

    private let apiKey: String?
    private let clientID: String?
    private let environment: SDKMode
    private var token: String?

    init() {
        apiKey = ExamplesKeys.apiKey
        clientID = ExamplesKeys.clientId
        environment = ExamplesKeys.environment
    }

    init(apiKey: String?, clientID: String?, environment: SDKMode = ExamplesKeys.environment) {
        self.apiKey = apiKey
        self.clientID = clientID
        self.environment = environment
    }

    func createPaymentIntent(request paymentIntentRequest: CreatePaymentIntentRequest) async throws -> PaymentIntent {
        try await sendAuthenticated { headers in
            try MerchantHTTPRequest(
                method: "POST",
                path: "api/v1/pa/payment_intents/create",
                headers: headers,
                encodable: paymentIntentRequest
            )
        }
    }

    func generateClientSecret(customerID: String) async throws -> String {
        let response: ClientSecretResponse = try await sendAuthenticated { headers in
            try MerchantHTTPRequest(
                method: "GET",
                path: "api/v1/pa/customers/\(customerID)/generate_client_secret",
                headers: headers
            )
        }
        return response.clientSecret
    }

    func createCustomer(request customerRequest: CustomerRequest) async throws -> Customer {
        try await sendAuthenticated { headers in
            try MerchantHTTPRequest(
                method: "POST",
                path: "api/v1/pa/customers/create",
                headers: headers,
                encodable: customerRequest
            )
        }
    }

    func createCheckoutSession(request checkoutSessionRequest: CreateCheckoutSessionRequest) async throws -> CheckoutSession {
        let session: CheckoutSession = try await sendAuthenticated { headers in
            try MerchantHTTPRequest(
                method: "POST",
                path: "api/v1/checkout/checkout_sessions/create",
                headers: headers,
                encodable: checkoutSessionRequest,
                keyEncodingStrategy: .convertToSnakeCase
            )
        }
        guard session.clientSecret?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty != nil else {
            throw NSError.airwallexError(localizedMessage: "Missing client_secret in checkout session response.")
        }
        return session
    }

    func retrieveCheckoutSession(_ sessionId: String) async throws -> CheckoutSession {
        try await sendAuthenticated { headers in
            try MerchantHTTPRequest(
                method: "GET",
                path: "api/v1/checkout/checkout_sessions/\(sessionId)",
                headers: headers
            )
        }
    }

    func retrievePaymentIntent(_ intentId: String, clientSecret: String?) async throws -> PaymentIntent {
        var headers = [String: String]()
        if let clientSecret {
            headers["client-secret"] = clientSecret
        }
        let request = try MerchantHTTPRequest(
            method: "GET",
            path: "api/v1/pa/payment_intents/\(intentId)",
            headers: headers
        )
        return try await MerchantAPITransport.send(try request.urlRequest(baseURL: paymentBaseURL))
    }

    private var paymentBaseURL: URL {
        environment.defaultBaseURL
    }

    private func sendAuthenticated<Response: Decodable>(
        _ makeRequest: ([String: String]) throws -> MerchantHTTPRequest
    ) async throws -> Response {
        let accessToken = try await authenticate(forceRefresh: false)
        do {
            let request = try makeRequest(["Authorization": "Bearer \(accessToken)"])
            return try await MerchantAPITransport.send(try request.urlRequest(baseURL: paymentBaseURL))
        } catch let error as MerchantAPIHTTPError where error.statusCode == 401 {
            await Self.tokenCache.invalidate()
            token = nil
            let refreshedToken = try await authenticate(forceRefresh: true)
            let retryRequest = try makeRequest(["Authorization": "Bearer \(refreshedToken)"])
            return try await MerchantAPITransport.send(try retryRequest.urlRequest(baseURL: paymentBaseURL))
        }
    }

    private func authenticate(forceRefresh: Bool) async throws -> String {
        guard let clientID = clientID?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty,
              let apiKey = apiKey?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty else {
            throw NSError.airwallexError(localizedMessage: "Missing Payment base url, client id or api key.")
        }
        let cacheKey = "\(environment.rawValue)|\(clientID)|\(apiKey)"
        if !forceRefresh, let cached = await Self.tokenCache.token(for: cacheKey) {
            token = cached
            return cached
        }
        let request = try MerchantHTTPRequest(
            method: "POST",
            path: "api/v1/authentication/login",
            headers: [
                "x-client-id": clientID,
                "x-api-key": apiKey
            ]
        )
        let response: AuthenticationResponse = try await MerchantAPITransport.send(try request.urlRequest(baseURL: paymentBaseURL))
        guard let newToken = response.token?.nilIfEmpty else {
            throw NSError.airwallexError(localizedMessage: "Failed to obtain access token.")
        }
        token = newToken
        await Self.tokenCache.store(newToken, for: cacheKey)
        return newToken
    }
}

private struct AuthenticationResponse: Decodable {
    let token: String?
}
