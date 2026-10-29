//
//  Address.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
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
    package init(_ address: AWXAddress) {
        self.init(
            countryCode: address.countryCode,
            state: address.state,
            city: address.city,
            street: address.street,
            postcode: address.postcode
        )
    }

    package var awxAddress: AWXAddress? {
        let fields = [countryCode, state, city, street, postcode]
        guard fields.contains(where: { ($0 ?? "").isEmpty == false }) else { return nil }
        let value = AWXAddress()
        value.countryCode = countryCode
        value.state = state
        value.city = city
        value.street = street
        value.postcode = postcode
        return value
    }
}
