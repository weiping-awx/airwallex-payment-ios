//
//  Bank.swift
//  AirwallexCore
//
//  Created by Weiping Li on 13/11/26.
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// One bank, normalized from the payment-intent and checkout-session payloads.
public struct Bank: Decodable, Equatable, Sendable {
    /// Value submitted for the schema bank field.
    public let name: String
    /// Label shown in the bank list. Nil when the payload omits it.
    public let displayName: String?
    /// PNG logo from `resources.logos.png`. SVG `logo_url` values are ignored.
    public let logoURL: URL?

    public init(name: String, displayName: String? = nil, logoURL: URL? = nil) {
        self.name = name
        self.displayName = displayName
        self.logoURL = logoURL
    }

    private enum CodingKeys: String, CodingKey {
        case name
        case bankName
        case displayName
        case resources
    }

    private struct Resources: Decodable {
        let logos: Logos?

        struct Logos: Decodable {
            let png: URL?
        }
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let bankName = try container.decodeIfPresent(String.self, forKey: .bankName)
        let name = try container.decodeIfPresent(String.self, forKey: .name)
        self.init(
            name: Self.submittedName(bankName: bankName, name: name),
            displayName: try container.decodeIfPresent(String.self, forKey: .displayName),
            logoURL: try container.decodeIfPresent(Resources.self, forKey: .resources)?.logos?.png
        )
    }

    private static func submittedName(bankName: String?, name: String?) -> String {
        if let bankName, !bankName.isEmpty {
            return bankName
        }
        return name ?? ""
    }
}
