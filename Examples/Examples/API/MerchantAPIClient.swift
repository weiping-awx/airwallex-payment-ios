//
//  APIClient.swift
//  Examples
//
//  Created by Hector.Huang on 2024/9/5.
//  Copyright © 2024 Airwallex. All rights reserved.
//

import Airwallex
import Foundation

protocol MerchantAPIClient {
    func createPaymentIntent(request: CreatePaymentIntentRequest) async throws -> PaymentIntent

    func generateClientSecret(customerID: String) async throws -> String

    func createCustomer(request: CustomerRequest) async throws -> Customer

    func createCheckoutSession(request: CreateCheckoutSessionRequest) async throws -> CheckoutSession

    func retrieveCheckoutSession(_ sessionId: String) async throws -> CheckoutSession

    func retrievePaymentIntent(_ intentId: String, clientSecret: String?) async throws -> PaymentIntent
}

extension MerchantAPIClient {

    func createPaymentIntent(
        amount: Decimal = Decimal(string: ExamplesKeys.amount) ?? 0,
        force3DS: Bool = false
    ) async throws -> PaymentIntent {
        let request = CreatePaymentIntentRequest(
            amount: amount,
            currency: ExamplesKeys.currency,
            order: DemoDataSource.createOrder(),
            metadata: ["id": 1],
            // If a returnURL is provided in payment_intents/confirm, it will override the one set in payment_intents/create
            returnUrl: ExamplesKeys.returnUrl,
            customerID: ExamplesKeys.customerId?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty,
            paymentMethodOptions: force3DS ? ["card": ["three_ds_action": "FORCE_3DS"]] : nil
        )
        return try await createPaymentIntent(request: request)
    }
}

enum Airwallex {
    static var apiClient: MerchantAPIClient {
        DirectAPIClient()
    }
}

/// Describes one demo-app HTTP call. The caller fills in the endpoint; `MerchantAPITransport` sends it.
struct MerchantHTTPRequest {
    var method: String
    var path: String
    var queryItems: [URLQueryItem] = []
    var headers: [String: String] = [:]
    var body: Data?

    init(
        method: String,
        path: String,
        queryItems: [URLQueryItem] = [],
        headers: [String: String] = [:],
        encodable: Encodable? = nil,
        keyEncodingStrategy: JSONEncoder.KeyEncodingStrategy = .useDefaultKeys
    ) throws {
        self.method = method
        self.path = path
        self.queryItems = queryItems
        self.headers = ["Content-Type": "application/json", "x-api-version": "2026-08-21"].merging(headers) { _, new in new }
        if let encodable {
            let encoder = JSONEncoder()
            encoder.keyEncodingStrategy = keyEncodingStrategy
            guard let data = try? encoder.encode(encodable) else {
                throw NSError.airwallexError(localizedMessage: "Unable to serialize JSON")
            }
            body = data
        }
    }

    func urlRequest(baseURL: URL) throws -> URLRequest {
        let root = baseURL.absoluteString.hasSuffix("/") ? String(baseURL.absoluteString.dropLast()) : baseURL.absoluteString
        let relativePath = path.hasPrefix("/") ? path : "/" + path
        guard var components = URLComponents(string: root + relativePath) else {
            throw NSError.airwallexError(localizedMessage: "Unable to unwrap URL")
        }
        if !queryItems.isEmpty {
            components.queryItems = queryItems
        }
        guard let url = components.url else {
            throw NSError.airwallexError(localizedMessage: "Unable to unwrap URL")
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.httpBody = body
        headers.forEach { request.setValue($1, forHTTPHeaderField: $0) }
        return request
    }
}

/// Error body returned when a demo or direct API call is not successful.
struct MerchantAPIErrorBody: Decodable {
    let message: String?
    /// Login failures use `error` instead of `message`.
    let error: String?

    var localizedMessage: String? {
        let value = message ?? error
        guard let value, !value.isEmpty else { return nil }
        return value
    }
}

struct MerchantAPIHTTPError: LocalizedError {
    let statusCode: Int
    let message: String

    var errorDescription: String? {
        "[\(statusCode)] \(message)"
    }
}

enum MerchantAPITransport {
    static func send<Response: Decodable>(_ request: URLRequest) async throws -> Response {
        let data = try await data(for: request)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(Response.self, from: data)
    }

    static func data(for request: URLRequest) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NSError.airwallexError(localizedMessage: "Invalid response from server")
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            throw MerchantAPIHTTPError(
                statusCode: httpResponse.statusCode,
                message: errorMessage(from: data)
            )
        }
        return data
    }

    private static func errorMessage(from data: Data) -> String {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        if let body = try? decoder.decode(MerchantAPIErrorBody.self, from: data),
           let message = body.localizedMessage {
            return message
        }
        return "Invalid response from server"
    }
}

struct ClientSecretResponse: Decodable {
    let clientSecret: String
}
