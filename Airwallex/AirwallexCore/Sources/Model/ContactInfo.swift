//
//  ContactInfo.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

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
    /// Creates a contact by preferring non-empty fields from `primary` and falling back to `fallback`.
    package init(merging primary: ContactInfo, with fallback: ContactInfo?) {
        let hasPrimaryName = primary.firstName.nilIfEmpty != nil || primary.lastName.nilIfEmpty != nil
        self.init(
            firstName: hasPrimaryName ? primary.firstName.nilIfEmpty : fallback?.firstName.nilIfEmpty,
            lastName: hasPrimaryName ? primary.lastName.nilIfEmpty : fallback?.lastName.nilIfEmpty,
            email: primary.email.nilIfEmpty ?? fallback?.email.nilIfEmpty,
            phoneNumber: primary.phoneNumber.nilIfEmpty ?? fallback?.phoneNumber.nilIfEmpty,
            address: primary.address?.populated ?? fallback?.address?.populated
        )
    }

    /// Joined first and last name, with surrounding whitespace removed.
    public var fullName: String {
        ((firstName ?? "") + " " + (lastName ?? ""))
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// This contact when at least one field is set. Nil when every field is missing or empty.
    package var populated: ContactInfo? {
        hasContactData ? self : nil
    }

    private var hasContactData: Bool {
        [firstName, lastName, email, phoneNumber].contains { $0.nilIfEmpty != nil }
            || address?.hasAddressData() == true
    }
}
