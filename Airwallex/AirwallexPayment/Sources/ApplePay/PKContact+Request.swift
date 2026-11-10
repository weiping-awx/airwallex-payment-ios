//
//  PKContact+Request.swift
//  AirwallexPayment
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Contacts
import Foundation
import PassKit

extension PKContact {
    /// Billing payload sent with an Apple Pay confirm request.
    func payloadForRequest() -> [String: Any] {
        var billing: [String: Any] = [:]

        if let name {
            if let givenName = name.givenName {
                billing["first_name"] = givenName
            }
            if let familyName = name.familyName {
                billing["last_name"] = familyName
            }
        }

        if let emailAddress {
            billing["email"] = emailAddress
        }

        if let phoneNumber {
            billing["phone_number"] = phoneNumber.stringValue
        }

        if let postalAddress {
            billing["address"] = [
                "city": postalAddress.city,
                "country_code": postalAddress.isoCountryCode,
                "postcode": postalAddress.postalCode,
                "state": postalAddress.state,
                "street": postalAddress.street
            ]
        }

        return billing
    }
}
