//
//  PaymentMethodSchemaAPITests.swift
//  AirwallexCoreTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCore
import Foundation
import Testing

@Suite
struct PaymentMethodSchemaAPITests {
    @Test func schemaRequestUsesTheSharedPaymentIntentEndpoint() throws {
        let client = makeClient()
        let request = GetPaymentMethodSchemaRequest(
            name: "ideal",
            transactionMode: .oneOff,
            lang: "en"
        )

        let urlRequest = try client.makeURLRequest(for: request)
        let query = queryItems(in: urlRequest.url)

        #expect(urlRequest.url?.host == "api-demo.airwallex.com")
        #expect(urlRequest.url?.path == "/api/v1/pa/config/payment_method_types/ideal")
        #expect(urlRequest.httpMethod == "GET")
        #expect(urlRequest.value(forHTTPHeaderField: "client-secret") == "pa-secret")
        #expect(urlRequest.value(forHTTPHeaderField: "Authorization") == nil)
        #expect(query["flow"] == PaymentMethodFlow.app.rawValue)
        #expect(query["transaction_mode"] == "oneoff")
        #expect(query["lang"] == "en")
    }

    @Test func decodesOnlineBankingSchema() throws {
        let data = try fixture("method_type_online_banking")
        let response = try decode(GetPaymentMethodSchemaResponse.self, from: data)
        let schema = try #require(response.fieldSchemas.first)

        #expect(response.name == "online_banking")
        #expect(response.displayName == "Online Banking")
        #expect(response.hasSchema)
        #expect(response.logoURL == URL(string: "https://checkout-demo.airwallex.com/static/media/online_banking.883438.png"))
        #expect(schema.transactionMode == .oneOff)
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
        let response = try decode(PagedResponse<Bank>.self, from: fixture("bank_list"))
        let bank = try #require(response.items.first)

        #expect(response.hasMore == false)
        #expect(bank.name == "bpi")
        #expect(bank.displayName == "BPI")
        #expect(bank.logoURL == URL(string: "https://checkout.airwallex.com/static/media/bpi.8889344.png"))
    }

    @Test func decodesCheckoutBanksAndIgnoresSvgLogo() throws {
        let response = try decode(PagedResponse<Bank>.self, from: Data("""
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
        let response = try decode(PagedResponse<Bank>.self, from: Data(#"{"items":[]}"#.utf8))

        #expect(response.hasMore == false)
        #expect(response.items.isEmpty)
    }
}

@Suite
struct PaymentConsentsAPITests {
    @Test func listRequestUsesClientSecretAndSnakeCaseQuery() throws {
        let request = GetPaymentConsentsRequest(
            customerId: "cus_1",
            status: .verified,
            nextTriggeredBy: .customer,
            merchantTriggerReason: .scheduled,
            pageNum: 0,
            pageSize: 1000
        )

        let urlRequest = try makeClient().makeURLRequest(for: request)
        let query = queryItems(in: urlRequest.url)

        #expect(urlRequest.url?.host == "api-demo.airwallex.com")
        #expect(urlRequest.url?.path == "/api/v1/pa/payment_consents")
        #expect(urlRequest.httpMethod == "GET")
        #expect(urlRequest.value(forHTTPHeaderField: "client-secret") == "pa-secret")
        #expect(query["customer_id"] == "cus_1")
        #expect(query["status"] == "VERIFIED")
        #expect(query["next_triggered_by"] == "customer")
        #expect(query["merchant_trigger_reason"] == "scheduled")
        #expect(query["page_num"] == "0")
        #expect(query["page_size"] == "1000")
    }

    @Test func listRequestOmitsUnsetFilters() throws {
        let request = GetPaymentConsentsRequest(customerId: "cus_1")
        let query = queryItems(in: try makeClient().makeURLRequest(for: request).url)

        #expect(query["customer_id"] == "cus_1")
        #expect(query["page_num"] == "0")
        #expect(query["page_size"] == "20")
        #expect(query["status"] == nil)
        #expect(query["next_triggered_by"] == nil)
        #expect(query["merchant_trigger_reason"] == nil)
    }

    @Test func listRequestOmitsNilMerchantTriggerReason() throws {
        let request = GetPaymentConsentsRequest(
            customerId: "cus_1",
            nextTriggeredBy: .merchant,
            merchantTriggerReason: nil
        )
        let query = queryItems(in: try makeClient().makeURLRequest(for: request).url)

        #expect(query["next_triggered_by"] == "merchant")
        #expect(query["merchant_trigger_reason"] == nil)
    }

    @Test func listRequestEncodesUnknownMerchantTriggerReason() throws {
        let request = GetPaymentConsentsRequest(
            customerId: "cus_1",
            nextTriggeredBy: .merchant,
            merchantTriggerReason: MerchantTriggerReason(rawValue: "future_reason")
        )
        let query = queryItems(in: try makeClient().makeURLRequest(for: request).url)

        #expect(query["next_triggered_by"] == "merchant")
        #expect(query["merchant_trigger_reason"] == "future_reason")
    }

    @Test func decodesVerifiedCardConsent() throws {
        let response = try decode(PagedResponse<PaymentConsent>.self, from: try fixture("payment_consents"))
        let consent = try #require(response.items.first)

        #expect(response.hasMore == false)
        #expect(consent.id == "cst_hkdmkbln4h6eoud0ua4")
        #expect(consent.status == .verified)
        #expect(consent.nextTriggeredBy == .customer)
        #expect(consent.customerId == "cus_hkdmfsn96h5vft0gz56")
        #expect(consent.createdAt == "2025-04-14T02:18:19+0000")
        #expect(consent.updatedAt == "2025-04-14T02:18:19+0000")
        #expect(consent.clientSecret == nil)
        #expect(consent.merchantTriggerReason == nil)
        #expect(consent.paymentMethod?.type == "card")
        #expect(consent.paymentMethod?.card?.fingerprint == "RZIQ1oT3j70T7OtvANY8YIz7FKM=")
        #expect(consent.paymentMethod?.card?.numberType == .pan)
    }

    @Test func disableRequestPostsConsentIdAndRequestId() throws {
        let request = DisablePaymentConsentRequest(id: "cst_1")
        let urlRequest = try makeClient().makeURLRequest(for: request)
        let body = try #require(urlRequest.httpBody)
        let json = try #require(JSONSerialization.jsonObject(with: body) as? [String: String])

        #expect(urlRequest.url?.path == "/api/v1/pa/payment_consents/cst_1/disable")
        #expect(urlRequest.httpMethod == "POST")
        #expect(urlRequest.value(forHTTPHeaderField: "client-secret") == "pa-secret")
        #expect(json["request_id"] == request.requestId)
    }
}

@Suite
struct PaymentMethodTypesAPITests {
    @Test func listRequestUsesSnakeCaseQueryAndBooleanTrue() throws {
        let request = GetPaymentMethodTypesRequest(
            transactionCurrency: "AUD",
            transactionMode: .oneOff,
            countryCode: "AU",
            lang: "en"
        )

        let query = queryItems(in: try makeClient().makeURLRequest(for: request).url)

        #expect(query["active"] == "true")
        #expect(query["page_num"] == "0")
        #expect(query["page_size"] == "20")
        #expect(query["flow"] == "inapp")
        #expect(query["transaction_currency"] == "AUD")
        #expect(query["transaction_mode"] == "oneoff")
        #expect(query["country_code"] == "AU")
        #expect(query["lang"] == "en")
        #expect(query["__resources"] == "true")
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
