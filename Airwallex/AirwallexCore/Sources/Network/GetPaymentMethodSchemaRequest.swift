//
//  GetPaymentMethodSchemaRequest.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// `GET /api/v1/pa/config/payment_method_types/{name}`.
/// Checkout sessions and payment intents use this same request.
public final class GetPaymentMethodSchemaRequest: APIRequest, Encodable {
    /// Payment method type, for example `ideal` or `online_banking`.
    public let name: String
    /// This SDK always requests the mobile app schema.
    private let flow = PaymentMethodFlow.app
    /// `oneoff` or `recurring`.
    public let transactionMode: TransactionMode?
    /// Language for display names.
    public let lang: String?

    public init(
        name: String,
        transactionMode: TransactionMode? = nil,
        lang: String? = nil
    ) {
        self.name = name
        self.transactionMode = transactionMode
        self.lang = lang
        super.init()
    }

    package override var path: String {
        "/api/v1/pa/config/payment_method_types/\(name)"
    }

    package override var keyEncodingStrategy: JSONEncoder.KeyEncodingStrategy { .convertToSnakeCase }

    package override var keyDecodingStrategy: JSONDecoder.KeyDecodingStrategy { .convertFromSnakeCase }

    package override var payload: (any Encodable)? { self }

    private enum CodingKeys: String, CodingKey {
        case flow
        case transactionMode
        case lang
    }
}

/// Schema payload for one payment method type.
public struct GetPaymentMethodSchemaResponse: Decodable, Equatable, Sendable {
    /// Payment method type.
    public let name: String
    /// Display name shown for the method.
    public let displayName: String
    /// PNG logo from `logos.png`.
    public let logoURL: URL?
    /// Whether the method collects extra fields.
    public let hasSchema: Bool
    /// Field schemas. Wire key is `field_schemas`.
    public let fieldSchemas: [PaymentMethodSchema]

    public init(
        name: String = "",
        displayName: String = "",
        logoURL: URL? = nil,
        hasSchema: Bool = false,
        fieldSchemas: [PaymentMethodSchema] = []
    ) {
        self.name = name
        self.displayName = displayName
        self.logoURL = logoURL
        self.hasSchema = hasSchema
        self.fieldSchemas = fieldSchemas
    }

    private enum CodingKeys: String, CodingKey {
        case name
        case displayName
        case logos
        case hasSchema
        case fieldSchemas
    }

    private struct Logos: Decodable {
        let png: URL?
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            name: try container.decodeIfPresent(String.self, forKey: .name) ?? "",
            displayName: try container.decodeIfPresent(String.self, forKey: .displayName) ?? "",
            logoURL: try container.decodeIfPresent(Logos.self, forKey: .logos)?.png,
            hasSchema: try container.decodeIfPresent(Bool.self, forKey: .hasSchema) ?? false,
            fieldSchemas: try container.decodeIfPresent([PaymentMethodSchema].self, forKey: .fieldSchemas) ?? []
        )
    }
}
