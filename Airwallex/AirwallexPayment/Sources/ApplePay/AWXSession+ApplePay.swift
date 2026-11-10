//
//  AWXSession+ApplePay.swift
//  AirwallexPayment
//
//  Created by Weiping Li on 2025/8/18.
//  Copyright © 2025 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
#if canImport(AirwallexCoreSwift)
import AirwallexCoreSwift
#endif
import PassKit

extension Session {
    func makePaymentRequestOrError() throws -> PKPaymentRequest {
        guard let options = applePayOptions else {
            throw NSError(
                domain: AWXSDKErrorDomain,
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Missing Apple Pay options in session."]
            )
        }

        guard !options.merchantIdentifier.isEmpty else {
            throw NSError(
                domain: AWXSDKErrorDomain,
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Missing merchant identifier in apple pay options."]
            )
        }

        try validate()

        let request = PKPaymentRequest()
        if let billing {
            request.billingContact = billing.convertToPaymentContact()
        }
        request.countryCode = countryCode
        request.currencyCode = currency
        request.merchantCapabilities = options.merchantCapabilities
        request.merchantIdentifier = options.merchantIdentifier

        let totalPriceItem = PKPaymentSummaryItem()
        totalPriceItem.type = .final
        totalPriceItem.amount = NSDecimalNumber(decimal: amount)
        totalPriceItem.label = options.totalPriceLabel ?? ""

        if let additionalItems = options.additionalPaymentSummaryItems, !additionalItems.isEmpty {
            request.paymentSummaryItems = additionalItems + [totalPriceItem]
        } else {
            request.paymentSummaryItems = [totalPriceItem]
        }

        request.requiredBillingContactFields = options.requiredBillingContactFields
        request.supportedCountries = options.supportedCountries
        request.supportedNetworks = options.supportedNetworks
        return request
    }
}
