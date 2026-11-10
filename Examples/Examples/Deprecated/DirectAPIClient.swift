//
//  DirectAPIClient.swift
//  Examples
//
//  Created by Hector.Huang on 2024/9/10.
//  Copyright © 2024 Airwallex. All rights reserved.
//

import Airwallex
import Foundation

class DirectAPIClient: MerchantAPIClient {
    private let apiKey: String?
    private let clientID: String?
    private var token: String?

    init() {
        apiKey = ExamplesKeys.apiKey
        clientID = ExamplesKeys.clientId
    }

    init(apiKey: String?, clientID: String?) {
        self.apiKey = apiKey
        self.clientID = clientID
    }

    func createPaymentIntent(request paymentIntentRequest: CreatePaymentIntentRequest) async throws -> PaymentIntent {
        try await authenticate()
        let request = try MerchantHTTPRequest(
            method: "POST",
            path: "api/v1/pa/payment_intents/create",
            headers: authorizationHeaders,
            encodable: paymentIntentRequest
        )
        return try await MerchantAPITransport.send(try request.urlRequest(baseURL: paymentBaseURL))
    }

    func generateClientSecret(customerID: String, apiKey _: String?, clientID _: String?) async throws -> String {
        try await authenticate()
        let request = try MerchantHTTPRequest(
            method: "GET",
            path: "api/v1/pa/customers/\(customerID)/generate_client_secret",
            headers: authorizationHeaders
        )
        let response: ClientSecretResponse = try await MerchantAPITransport.send(try request.urlRequest(baseURL: paymentBaseURL))
        return response.clientSecret
    }

    func createCustomer(request customerRequest: CustomerRequest) async throws -> Customer {
        try await authenticate()
        let request = try MerchantHTTPRequest(
            method: "POST",
            path: "api/v1/pa/customers/create",
            headers: authorizationHeaders,
            encodable: customerRequest
        )
        return try await MerchantAPITransport.send(try request.urlRequest(baseURL: paymentBaseURL))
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
        ExamplesKeys.environment.defaultBaseURL
    }

    private var authorizationHeaders: [String: String] {
        guard let token else { return [:] }
        return ["Authorization": "Bearer \(token)"]
    }

    private func authenticate() async throws {
        guard let clientID, let apiKey else {
            throw NSError.airwallexError(localizedMessage: "Missing Payment base url, client id or api key.")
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
        token = response.token
    }
}

private struct AuthenticationResponse: Decodable {
    let token: String?
}
