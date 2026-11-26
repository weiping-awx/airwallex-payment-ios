//
//  PaymentMethodTypeConfig.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// One catalog payment method.
///
/// `cardSchemes` accepts either scheme names or `{ "name": "visa" }` objects.
public struct PaymentMethodTypeConfig: Decodable, Equatable, Sendable {
    /// Payment method type, for example `card` or `ideal`. Required.
    public let name: String
    /// Display name shown in the method list. Decoding uses a capitalized `name` when this is missing or blank.
    public let displayName: String
    /// `oneoff` or `recurring`. An empty `rawValue` means the payload omitted it.
    public let transactionMode: TransactionMode
    /// Whether the method is active. Missing values decode as `true`.
    public let active: Bool
    /// Card schemes. Present for `card`. Optional.
    public let cardSchemes: [CardBrand]?
    /// Logo and schema flag. Decoding uses `hasSchema: false` and no logo when this is missing.
    public let resources: Resources
    /// Whether this method collects extra fields. Same value as `resources.hasSchema`.
    public var hasSchema: Bool { resources.hasSchema }

    public init(
        name: String,
        displayName: String,
        transactionMode: TransactionMode,
        active: Bool = true,
        cardSchemes: [CardBrand]? = nil,
        resources: Resources
    ) {
        self.name = name
        self.displayName = displayName
        self.transactionMode = transactionMode
        self.active = active
        self.cardSchemes = cardSchemes
        self.resources = resources
    }

    private enum CodingKeys: String, CodingKey {
        case name
        case displayName
        case transactionMode
        case active
        case cardSchemes
        case resources
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let name = try container.decode(String.self, forKey: .name)
        let displayName = try container.decodeIfPresent(String.self, forKey: .displayName)
        let transactionMode = try container.decodeIfPresent(TransactionMode.self, forKey: .transactionMode)
        self.init(
            name: name,
            displayName: displayName ?? name.capitalized,
            transactionMode: transactionMode ?? TransactionMode(rawValue: ""),
            active: try container.decodeIfPresent(Bool.self, forKey: .active) ?? true,
            cardSchemes: try Self.cardSchemes(from: container),
            resources: try container.decodeIfPresent(Resources.self, forKey: .resources) ?? Resources()
        )
    }

    private static func cardSchemes(from container: KeyedDecodingContainer<CodingKeys>) throws -> [CardBrand]? {
        guard container.contains(.cardSchemes), try !container.decodeNil(forKey: .cardSchemes) else {
            return nil
        }
        var schemes = try container.nestedUnkeyedContainer(forKey: .cardSchemes)
        var brands = [CardBrand]()
        while !schemes.isAtEnd {
            brands.append(try schemes.decode(CardSchemeEntry.self).brand)
        }
        return brands
    }

    /// Logo and schema availability. `logoURL` is the PNG logo.
    public struct Resources: Decodable, Equatable, Sendable {
        public let hasSchema: Bool
        public let logoURL: URL?

        public init(hasSchema: Bool = false, logoURL: URL? = nil) {
            self.hasSchema = hasSchema
            self.logoURL = logoURL
        }

        private enum CodingKeys: String, CodingKey {
            case hasSchema
            case logos
        }

        private struct Logos: Decodable {
            let png: String?
        }

        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            let png = try container.decodeIfPresent(Logos.self, forKey: .logos)?.png
            self.init(
                hasSchema: try container.decodeIfPresent(Bool.self, forKey: .hasSchema) ?? false,
                logoURL: png.flatMap(URL.init(string:))
            )
        }
    }

    private struct CardSchemeEntry: Decodable {
        let brand: CardBrand

        init(from decoder: any Decoder) throws {
            if let brand = try? decoder.singleValueContainer().decode(CardBrand.self) {
                self.brand = brand
                return
            }
            let container = try decoder.container(keyedBy: CodingKeys.self)
            brand = try container.decode(CardBrand.self, forKey: .name)
        }

        private enum CodingKeys: String, CodingKey {
            case name
        }
    }
}
