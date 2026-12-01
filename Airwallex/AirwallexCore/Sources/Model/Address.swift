//
//  Address.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// Customer or billing address.
public struct Address: Codable, Equatable, Sendable {
    /// The two-letter country code in ISO 3166-1 alpha-2 format.
    public let countryCode: String?
    /// State or province of the address. Maximum of 100 characters.
    public let state: String?
    /// City of the address. Maximum of 100 characters.
    public let city: String?
    /// Street of the address. Maximum of 1000 characters.
    public let street: String?
    /// Postcode of the address. Maximum of 10 characters.
    public let postcode: String?

    public init(
        countryCode: String? = nil,
        state: String? = nil,
        city: String? = nil,
        street: String? = nil,
        postcode: String? = nil
    ) {
        self.countryCode = countryCode
        self.state = state
        self.city = city
        self.street = street
        self.postcode = postcode
    }
}

extension Address {
    /// This address when at least one field is set. Nil when every field is missing or empty.
    package var populated: Address? {
        hasAddressData() ? self : nil
    }

    package func hasAddressData() -> Bool {
        [countryCode, state, city, street, postcode]
            .contains { $0.nilIfEmpty != nil }
    }
}
