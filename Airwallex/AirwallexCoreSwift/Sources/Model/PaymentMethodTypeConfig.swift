//
//  PaymentMethodTypeConfig.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// One catalog payment method.
///
/// `cardSchemes` accepts either scheme names or `{ "name": "visa" }` objects.
public struct PaymentMethodTypeConfig: Decodable, Equatable {
    /// Payment method type, for example `card` or `ideal`. Required.
    public let name: String
    /// Display name shown in the method list. Decoding uses a capitalized `name` when this is missing or blank.
    public let displayName: String
    /// `oneoff` or `recurring`. An empty string means the payload omitted it.
    public let transactionMode: String
    /// Whether the method is active. Missing values decode as `true`.
    public let active: Bool
    /// Card scheme names. Present for `card`. Optional.
    public let cardSchemes: [String]?
    /// Logo and schema flag. Decoding uses `hasSchema: false` and no logo when this is missing.
    public let resources: Resources
    /// Whether this method collects extra fields. Same value as `resources.hasSchema`.
    public var hasSchema: Bool { resources.hasSchema }

    public init(
        name: String,
        displayName: String,
        transactionMode: String = "",
        active: Bool = true,
        cardSchemes: [String]? = nil,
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
        let transactionMode = try container.decodeIfPresent(String.self, forKey: .transactionMode)
        self.init(
            name: name,
            displayName: displayName ?? name.capitalized,
            transactionMode: transactionMode ?? "",
            active: try container.decodeIfPresent(Bool.self, forKey: .active) ?? true,
            cardSchemes: try Self.cardSchemeNames(from: container),
            resources: try container.decodeIfPresent(Resources.self, forKey: .resources) ?? Resources()
        )
    }

    private static func cardSchemeNames(from container: KeyedDecodingContainer<CodingKeys>) throws -> [String]? {
        guard container.contains(.cardSchemes), try !container.decodeNil(forKey: .cardSchemes) else {
            return nil
        }
        var schemes = try container.nestedUnkeyedContainer(forKey: .cardSchemes)
        var names = [String]()
        while !schemes.isAtEnd {
            names.append(try schemes.decode(CardSchemeName.self).name)
        }
        return names
    }

    /// Logo and schema availability. `logoURL` is the PNG logo, matching `AWXResources`.
    public struct Resources: Decodable, Equatable {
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

    private struct CardSchemeName: Decodable {
        let name: String

        init(from decoder: any Decoder) throws {
            if let name = try? decoder.singleValueContainer().decode(String.self) {
                self.name = name
                return
            }
            let container = try decoder.container(keyedBy: CodingKeys.self)
            name = try container.decode(String.self, forKey: .name)
        }

        private enum CodingKeys: String, CodingKey {
            case name
        }
    }
}

extension PaymentMethodTypeConfig {
    /// Adds Maestro when Mastercard is offered and Maestro is absent.
    ///
    /// Decoding leaves the payload unchanged. Method providers call this before showing the method.
    package func includingMaestroIfNeeded() -> PaymentMethodTypeConfig {
        guard var names = cardSchemes else { return self }
        let containsMastercard = names.contains {
            $0.caseInsensitiveCompare("mastercard") == .orderedSame
        }
        let containsMaestro = names.contains {
            $0.caseInsensitiveCompare("maestro") == .orderedSame
        }
        guard containsMastercard && !containsMaestro else { return self }
        names.append("maestro")
        return PaymentMethodTypeConfig(
            name: name,
            displayName: displayName,
            transactionMode: transactionMode,
            active: active,
            cardSchemes: names,
            resources: resources
        )
    }
}
