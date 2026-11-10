//
//  ContactInfo+PKContact.swift
//  AirwallexPayment
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCoreSwift)
import AirwallexCoreSwift
#endif
import Contacts
import Foundation
import PassKit

extension ContactInfo {
    /// Billing details as an Apple Pay contact.
    func convertToPaymentContact() -> PKContact {
        let contact = PKContact()

        var nameComponents = PersonNameComponents()
        nameComponents.givenName = firstName
        nameComponents.familyName = lastName

        let postalAddress = CNMutablePostalAddress()
        if let city = address?.city {
            postalAddress.city = city
        }
        if let street = address?.street {
            postalAddress.street = street
        }
        if let countryCode = address?.countryCode {
            postalAddress.isoCountryCode = countryCode
        }
        if let state = address?.state {
            postalAddress.state = state
        }
        if let postcode = address?.postcode {
            postalAddress.postalCode = postcode
        }

        contact.name = nameComponents
        contact.emailAddress = email
        if let phoneNumber {
            contact.phoneNumber = CNPhoneNumber(stringValue: phoneNumber)
        }
        contact.postalAddress = postalAddress
        return contact
    }
}
