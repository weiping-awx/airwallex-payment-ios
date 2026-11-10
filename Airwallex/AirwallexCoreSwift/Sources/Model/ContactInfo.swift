//
//  ContactInfo.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import Foundation

/// Customer or billing information.
public struct ContactInfo: Codable, Equatable, Sendable {
    /// First name of the customer. Maximum length is 128.
    public let firstName: String?
    /// Last name of the customer. Maximum length is 128.
    public let lastName: String?
    /// Email address of the customer.
    public let email: String?
    /// Phone number of the customer.
    public let phoneNumber: String?
    /// The billing or customer address.
    public let address: Address?

    public init(
        firstName: String? = nil,
        lastName: String? = nil,
        email: String? = nil,
        phoneNumber: String? = nil,
        address: Address? = nil
    ) {
        self.firstName = firstName
        self.lastName = lastName
        self.email = email
        self.phoneNumber = phoneNumber
        self.address = address
    }

    public init(
        name: String?,
        email: String? = nil,
        phoneNumber: String? = nil,
        address: Address? = nil
    ) {
        let parts = name?
            .split(whereSeparator: \.isWhitespace)
            .map(String.init) ?? []
        let firstName = parts.first
        let lastName = parts.count > 1 ? parts.dropFirst().joined(separator: " ") : nil
        self.init(
            firstName: firstName,
            lastName: lastName,
            email: email,
            phoneNumber: phoneNumber,
            address: address
        )
    }

    private enum CodingKeys: String, CodingKey {
        case name
        case firstName
        case lastName
        case email
        case phoneNumber
        case address
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let email = try container.decodeIfPresent(String.self, forKey: .email)
        let phoneNumber = try container.decodeIfPresent(String.self, forKey: .phoneNumber)
        let address = try container.decodeIfPresent(Address.self, forKey: .address)
        if container.contains(.firstName) || container.contains(.lastName) {
            self.init(
                firstName: try container.decodeIfPresent(String.self, forKey: .firstName),
                lastName: try container.decodeIfPresent(String.self, forKey: .lastName),
                email: email,
                phoneNumber: phoneNumber,
                address: address
            )
        } else {
            self.init(
                name: try container.decodeIfPresent(String.self, forKey: .name),
                email: email,
                phoneNumber: phoneNumber,
                address: address
            )
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(firstName, forKey: .firstName)
        try container.encodeIfPresent(lastName, forKey: .lastName)
        try container.encodeIfPresent(email, forKey: .email)
        try container.encodeIfPresent(phoneNumber, forKey: .phoneNumber)
        if let address, let countryCode = address.countryCode, !countryCode.isEmpty {
            try container.encode(address, forKey: .address)
        }
    }
}

extension ContactInfo {
    /// Joined first and last name, with surrounding whitespace removed.
    public var fullName: String {
        ((firstName ?? "") + " " + (lastName ?? ""))
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// This contact when at least one field is set. Nil when every field is missing or empty.
    package var populated: ContactInfo? {
        hasContactData ? self : nil
    }

    package init(_ billing: AWXPlaceDetails) {
        self.init(
            firstName: billing.firstName,
            lastName: billing.lastName,
            email: billing.email,
            phoneNumber: billing.phoneNumber,
            address: billing.address.map(Address.init)
        )
    }

    /// Converts this contact into `AWXPlaceDetails`. Nil when the contact has no data.
    package var placeDetails: AWXPlaceDetails? {
        guard hasContactData else { return nil }
        let billing = AWXPlaceDetails()
        billing.firstName = firstName ?? ""
        billing.lastName = lastName ?? ""
        billing.email = email
        billing.phoneNumber = phoneNumber
        billing.address = address?.awxAddress
        return billing
    }

    private var hasContactData: Bool {
        let values = [
            firstName,
            lastName,
            email,
            phoneNumber,
            address?.countryCode,
            address?.state,
            address?.city,
            address?.street,
            address?.postcode
        ]
        return values.contains { ($0 ?? "").isEmpty == false }
    }
}
