//
//  PaymentMethodSchemaAPITests.swift
//  AirwallexCoreSwiftTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexCoreSwift
import Foundation
import Testing

@Suite
struct PaymentMethodSchemaAPITests {
    @Test func schemaRequestUsesTheSharedPaymentIntentEndpoint() throws {
        let client = makeClient()
        let request = GetPaymentMethodSchemaRequest(
            name: "ideal",
            transactionMode: "oneoff",
            lang: "en"
        )

        let urlRequest = try client.makeURLRequest(for: request)
        let query = queryItems(in: urlRequest.url)

        #expect(urlRequest.url?.host == "api-demo.airwallex.com")
        #expect(urlRequest.url?.path == "/api/v1/pa/config/payment_method_types/ideal")
        #expect(urlRequest.httpMethod == "GET")
        #expect(urlRequest.value(forHTTPHeaderField: "client-secret") == "pa-secret")
        #expect(urlRequest.value(forHTTPHeaderField: "Authorization") == nil)
        #expect(query["flow"] == PaymentMethodFlow.app)
        #expect(query["transaction_mode"] == "oneoff")
        #expect(query["lang"] == "en")
        #expect(request.responseClass() == nil)
    }

    @Test func decodesOnlineBankingSchema() throws {
        let data = try fixture("method_type_online_banking")
        let response = try decode(GetPaymentMethodSchemaResponse.self, from: data)
        let schema = try #require(response.fieldSchemas.first)

        #expect(response.name == "online_banking")
        #expect(response.displayName == "Online Banking")
        #expect(response.hasSchema)
        #expect(response.logoURL == URL(string: "https://checkout-demo.airwallex.com/static/media/online_banking.883438.png"))
        #expect(schema.transactionMode == "oneoff")
        let bank = schema.fields.first { $0.name == "bank_name" }
        #expect(bank?.type == SchemaField.FieldType.banks)
        #expect(bank?.uiType == SchemaField.UIType.logoList)
        #expect(schema.fields.filter { !$0.hidden && $0.uiType != SchemaField.UIType.logoList }.map(\.name) == [
            "shopper_name", "shopper_email", "shopper_phone"
        ])
        #expect(schema.fields.filter(\.hidden).map(\.name) == ["country_code"])
        #expect(schema.fields.first { $0.name == "country_code" }?.uiType == .list)
        #expect(schema.fields.first { $0.name == "country_code" }?.type == .enumeration)
        #expect(schema.fields.first { $0.name == "country_code" }?.candidates.map(\.value) == ["EE", "LT", "LV", "TH", "PH"])
    }
}

@Suite
struct AvailableBanksAPITests {
    @Test func paymentIntentRequestUsesClientSecretAndSnakeCaseQuery() throws {
        let request = bankRequest(isCheckoutSession: false)
        let urlRequest = try makeClient().makeURLRequest(for: request)
        let query = queryItems(in: urlRequest.url)

        #expect(urlRequest.url?.host == "api-demo.airwallex.com")
        #expect(urlRequest.url?.path == "/api/v1/pa/config/banks")
        #expect(urlRequest.httpMethod == "GET")
        #expect(urlRequest.value(forHTTPHeaderField: "client-secret") == "pa-secret")
        #expect(urlRequest.value(forHTTPHeaderField: "Authorization") == nil)
        #expect(query["payment_method_type"] == "ideal")
        #expect(query["country_code"] == "NL")
        #expect(query["lang"] == "en")
        #expect(query["__all_logos"] == "true")
        #expect(query["paymentMethodType"] == nil)
    }

    @Test func checkoutRequestUsesBearerTokenAndCamelCaseQuery() throws {
        let request = bankRequest(isCheckoutSession: true)
        let urlRequest = try makeClient().makeURLRequest(for: request)
        let query = queryItems(in: urlRequest.url)

        #expect(urlRequest.url?.host == "checkout-demo.airwallex.com")
        #expect(urlRequest.url?.path == "/api/v1/payer/checkout_sessions/banks")
        #expect(urlRequest.httpMethod == "GET")
        #expect(urlRequest.value(forHTTPHeaderField: "Authorization") == "Bearer checkout-token")
        #expect(urlRequest.value(forHTTPHeaderField: "client-secret") == nil)
        #expect(query["paymentMethodType"] == "ideal")
        #expect(query["countryCode"] == "NL")
        #expect(query["lang"] == "en")
        #expect(query["__all_logos"] == "true")
        #expect(query["payment_method_type"] == nil)
    }

    @Test func decodesPaymentIntentBanksFromPngLogo() throws {
        let response = try decode(GetAvailableBanksResponse.self, from: fixture("bank_list"))
        let bank = try #require(response.items.first)

        #expect(response.hasMore == false)
        #expect(bank.name == "bpi")
        #expect(bank.displayName == "BPI")
        #expect(bank.logoURL == URL(string: "https://checkout.airwallex.com/static/media/bpi.8889344.png"))
    }

    @Test func decodesCheckoutBanksAndIgnoresSvgLogo() throws {
        let response = try decode(GetAvailableBanksResponse.self, from: Data("""
        {
          "hasMore": true,
          "items": [
            {
              "name": "INGBNL2A",
              "displayName": "ING",
              "logoUrl": "https://session.example/ing.svg",
              "resources": {
                "logos": { "png": "https://session.example/ing.png" },
                "logoUrl": "https://session.example/ing.svg"
              }
            },
            {
              "name": "RABONL2U",
              "displayName": "Rabobank",
              "logoUrl": "https://session.example/rabo.svg"
            }
          ]
        }
        """.utf8))

        #expect(response.hasMore)
        #expect(response.items.map(\.name) == ["INGBNL2A", "RABONL2U"])
        #expect(response.items.map(\.displayName) == ["ING", "Rabobank"] as [String?])
        #expect(response.items.map(\.logoURL) == [
            URL(string: "https://session.example/ing.png"),
            nil
        ])
    }

    @Test func missingHasMoreDecodesAsFalse() throws {
        let response = try decode(GetAvailableBanksResponse.self, from: Data(#"{"items":[]}"#.utf8))

        #expect(response.hasMore == false)
        #expect(response.items.isEmpty)
    }
}

private func bankRequest(isCheckoutSession: Bool) -> GetAvailableBanksRequest {
    GetAvailableBanksRequest(
        paymentMethodType: "ideal",
        isCheckoutSession: isCheckoutSession,
        countryCode: "NL",
        lang: "en"
    )
}

private func makeClient() -> APIClient {
    APIClient(
        baseURL: URL(string: "https://api-demo.airwallex.com/")!,
        checkoutBaseURL: URL(string: "https://checkout-demo.airwallex.com/")!,
        credential: { kind in
            switch kind {
            case .clientSecret:
                return "pa-secret"
            case .checkoutToken:
                return "checkout-token"
            }
        }
    )
}

private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    return try decoder.decode(type, from: data)
}

private func fixture(_ name: String) throws -> Data {
    let airwallex = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
    return try Data(contentsOf: airwallex.appendingPathComponent("AirwallexPaymentSheetTests/Resources/\(name).json"))
}

private func queryItems(in url: URL?) -> [String: String] {
    guard let url else { return [:] }
    let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
    return Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
}
