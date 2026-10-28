//
//  RequestCheckoutResponse+Models.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import Foundation

extension RequestCheckoutResponse {
    /// Consent options for `SUBSCRIPTION` and `SETUP`. A `PAYMENT` checkout has none.
    package var paymentConsentOptions: PaymentConsentOptions? {
        switch mode {
        case .subscription, .setup:
            let nextTriggeredBy = configuration.paymentOptions?.paymentMethodSave?.nextTriggeredBy ?? .customer
            return PaymentConsentOptions(nextTriggeredBy: nextTriggeredBy)
        case .payment:
            return nil
        }
    }

    /// Billing details from the checkout customer. Nil when the customer has no contact data.
    package var billingDetails: AWXPlaceDetails? {
        guard let customer else { return nil }
        let nameParts = customer.name?
            .split(whereSeparator: \.isWhitespace)
            .map(String.init) ?? []
        let firstName = nameParts.first ?? ""
        let lastName = nameParts.dropFirst().joined(separator: " ")
        let address = placeAddress(from: customer.address)
        let hasContact = !firstName.isEmpty
            || !lastName.isEmpty
            || !(customer.email ?? "").isEmpty
            || !(customer.phoneNumber ?? "").isEmpty
            || address != nil
        guard hasContact else { return nil }
        let billing = AWXPlaceDetails()
        billing.firstName = firstName
        billing.lastName = lastName
        billing.email = customer.email
        billing.phoneNumber = customer.phoneNumber
        billing.address = address
        return billing
    }

    private func placeAddress(from address: Address?) -> AWXAddress? {
        guard let address else { return nil }
        let fields = [address.countryCode, address.state, address.city, address.street, address.postcode]
        guard fields.contains(where: { ($0 ?? "").isEmpty == false }) else { return nil }
        let value = AWXAddress()
        value.countryCode = address.countryCode
        value.state = address.state
        value.city = address.city
        value.street = address.street
        value.postcode = address.postcode
        return value
    }
}
