//
//  ApplePayOptions.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation
import PassKit

/// Options used to construct a `PKPaymentRequest` for Apple Pay.
public struct ApplePayOptions {
    /// Networks the SDK accepts when the caller does not pass a custom list.
    public static let defaultSupportedNetworks: [PKPaymentNetwork] = [
        .visa,
        .masterCard,
        .chinaUnionPay,
        .amex,
        .discover,
        .JCB,
        .maestro
    ]

    /// Apple Pay merchant identifier.
    public var merchantIdentifier: String

    /// Payment networks supported by the merchant.
    ///
    /// This constrains the cards that may fund the payment. The default includes Visa, Mastercard, UnionPay, Amex, Discover, JCB, and Maestro.
    public var supportedNetworks: [PKPaymentNetwork]

    /// Extra payment summary items.
    ///
    /// The SDK adds a final `PKPaymentSummaryItem` from the session total and `totalPriceLabel`.
    /// The sum of these items must equal the total amount set on the session. The default is `nil`.
    public var additionalPaymentSummaryItems: [PKPaymentSummaryItem]?

    /// Apple Pay merchant capabilities. The default includes 3DS, EMV, credit, and debit.
    public var merchantCapabilities: PKMerchantCapability

    /// Billing fields required to process the transaction. The default is an empty set.
    public var requiredBillingContactFields: Set<PKContactField>

    /// ISO 3166 country codes that limit payments to cards from those countries.
    /// `nil` allows every country.
    public var supportedCountries: Set<String>?

    /// Description of the total price. The default is `nil`.
    public var totalPriceLabel: String?

    /// Creates Apple Pay options.
    /// - Parameters:
    ///   - merchantIdentifier: Apple Pay merchant identifier.
    ///   - additionalPaymentSummaryItems: Extra summary lines shown in the Apple Pay sheet.
    ///   - merchantCapabilities: Capabilities the merchant supports.
    ///   - requiredBillingContactFields: Billing fields Apple Pay must collect.
    ///   - supportedCountries: Country codes that limit eligible cards.
    ///   - supportedNetworks: Networks that may fund the payment.
    ///   - totalPriceLabel: Description of the total price.
    public init(
        merchantIdentifier: String,
        additionalPaymentSummaryItems: [PKPaymentSummaryItem]? = nil,
        merchantCapabilities: PKMerchantCapability = [.threeDSecure, .emv, .debit, .credit],
        requiredBillingContactFields: Set<PKContactField> = [],
        supportedCountries: Set<String>? = nil,
        supportedNetworks: [PKPaymentNetwork] = ApplePayOptions.defaultSupportedNetworks,
        totalPriceLabel: String? = nil
    ) {
        self.merchantIdentifier = merchantIdentifier
        self.supportedNetworks = supportedNetworks
        self.additionalPaymentSummaryItems = additionalPaymentSummaryItems
        self.merchantCapabilities = merchantCapabilities
        self.requiredBillingContactFields = requiredBillingContactFields
        self.supportedCountries = supportedCountries
        self.totalPriceLabel = totalPriceLabel
    }
}
