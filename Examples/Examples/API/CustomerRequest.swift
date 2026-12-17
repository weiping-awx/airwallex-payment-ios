//
//  CustomerRequest.swift
//  Examples
//
//  Created by Hector.Huang on 2024/9/6.
//  Copyright © 2024 Airwallex. All rights reserved.
//

import Foundation

class CustomerRequest: Encodable {
    let requestID = UUID().uuidString
    let merchantCustomerID = UUID().uuidString
    let firstName: String?
    let lastName: String?
    let email: String?
    let phoneNumber: String?
    let address: Address?
    let additionalInfo: [String: Any]?
    let metadata: [String: Int]
    let apiKey: String?
    let clientID: String?

    struct Address: Encodable {
        let countryCode: String
        let city: String?
        let postcode: String?
        let state: String?
        let street: String?

        enum CodingKeys: String, CodingKey {
            case countryCode = "country_code"
            case city
            case postcode
            case state
            case street
        }

        init(
            countryCode: String,
            city: String? = nil,
            postcode: String? = nil,
            state: String? = nil,
            street: String? = nil
        ) {
            self.countryCode = countryCode
            self.city = city
            self.postcode = postcode
            self.state = state
            self.street = street
        }
    }
    
    enum CodingKeys: String, CodingKey {
        case requestID = "request_id"
        case merchantCustomerID = "merchant_customer_id"
        case firstName = "first_name"
        case lastName = "last_name"
        case email
        case phoneNumber = "phone_number"
        case address
        case additionalInfo = "additional_info"
        case metadata
        case apiKey
        case clientID = "clientId"
    }
    
    init(
        firstName: String?,
        lastName: String?,
        email: String?,
        phoneNumber: String?,
        address: Address? = nil,
        additionalInfo: [String: Any]?,
        metadata: [String: Int],
        apiKey: String?,
        clientID: String?
    ) {
        self.firstName = firstName
        self.lastName = lastName
        self.email = email
        self.phoneNumber = phoneNumber
        self.address = address
        self.additionalInfo = additionalInfo
        self.metadata = metadata
        self.apiKey = apiKey
        self.clientID = clientID
    }
    
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(requestID, forKey: .requestID)
        try container.encode(merchantCustomerID, forKey: .merchantCustomerID)
        try container.encodeIfPresent(firstName, forKey: .firstName)
        try container.encodeIfPresent(lastName, forKey: .lastName)
        try container.encodeIfPresent(email, forKey: .email)
        try container.encodeIfPresent(phoneNumber, forKey: .phoneNumber)
        try container.encodeIfPresent(address, forKey: .address)
        if let additionalInfo {
            var nestedContainer = container.nestedContainer(keyedBy: StringCodingKey.self, forKey: .additionalInfo)
            try additionalInfo.forEach { key, value in
                if let stringValue = value as? String {
                    try nestedContainer.encode(stringValue, forKey: .init(stringValue: key))
                } else if let boolValue = value as? Bool {
                    try nestedContainer.encode(boolValue, forKey: .init(stringValue: key))
                }
            }
        }
        try container.encode(metadata, forKey: .metadata)
        try container.encodeIfPresent(apiKey, forKey: .apiKey)
        try container.encodeIfPresent(clientID, forKey: .clientID)
    }
    
    private struct StringCodingKey: CodingKey {
        var stringValue: String
        var intValue: Int? { return nil }

        init(stringValue: String) {
            self.stringValue = stringValue
        }

        init?(intValue: Int) {
            return nil
        }
    }
}
