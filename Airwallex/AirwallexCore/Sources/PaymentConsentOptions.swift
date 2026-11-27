//
//  PaymentConsentOptions.swift
//  Airwallex
//
//  Created by Weiping Li on 2025/8/18.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Foundation

/// The associated Payment Consent to set up along with the Payment Intent.
public struct PaymentConsentOptions: Equatable, Sendable {
    /// The party to trigger subsequent payments. One of `merchant`, `customer`.
    public let nextTriggeredBy: NextTriggerBy

    /// Indicate whether the subsequent payments are scheduled.
    /// Only applicable when `next_triggered_by` is `merchant`. One of `scheduled`, `unscheduled`, `installments`, or `nil`. Default: `nil`
    /// Note: Automatically set to `nil` when `nextTriggeredBy` is `.customer`
    public let merchantTriggerReason: MerchantTriggerReason?

    /// Terms to specify how this Payment Consent will be used.
    /// Optional.
    public let termsOfUse: TermsOfUse?

    /// When `true`, `ConfirmPaymentRequest` omits `paymentConsent` on the wire so BCS can enrich it.
    package let isOmittable: Bool

    /// Creates a new payment consent options instance for recurring payments.
    ///
    /// - Parameters:
    ///   - nextTriggeredBy: Specifies which party will trigger subsequent payments.
    ///                      Use `.merchant` when merchant initiates future payments,
    ///                      or `.customer` when customer initiates future payments.
    ///   - merchantTriggerReason: Indicates whether subsequent payments are scheduled.
    ///                           Only applicable when nextTriggeredBy is `.merchant`.
    ///                           Default value is `nil`.
    ///   - termsOfUse: Terms to specify how this Payment Consent will be used.
    public init(
        nextTriggeredBy: NextTriggerBy,
        merchantTriggerReason: MerchantTriggerReason? = nil,
        termsOfUse: TermsOfUse? = nil
    ) {
        self.init(
            nextTriggeredBy: nextTriggeredBy,
            isOmittable: false,
            merchantTriggerReason: merchantTriggerReason,
            termsOfUse: termsOfUse
        )
    }

    package init(
        nextTriggeredBy: NextTriggerBy,
        isOmittable: Bool,
        merchantTriggerReason: MerchantTriggerReason? = nil,
        termsOfUse: TermsOfUse? = nil,
    ) {
        self.nextTriggeredBy = nextTriggeredBy
        self.merchantTriggerReason = nextTriggeredBy == .customer ? nil : merchantTriggerReason
        self.termsOfUse = termsOfUse
        self.isOmittable = isOmittable
    }
    
    package func validate() throws(AirwallexError) {
        if nextTriggeredBy == .customer {
            guard merchantTriggerReason == nil else {
                throw AirwallexError(
                    code: .invalidSession,
                    message: "merchant trigger reason should be nil for CIT recurring options"
                )
            }
        }
    }
}

extension PaymentConsentOptions: Encodable {
    enum CodingKeys: String, CodingKey {
        case nextTriggeredBy
        case merchantTriggerReason
        case termsOfUse
    }
    
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(nextTriggeredBy, forKey: .nextTriggeredBy)
        if nextTriggeredBy == .merchant {
            try container.encodeIfPresent(merchantTriggerReason, forKey: .merchantTriggerReason)
        }
        try container.encodeIfPresent(termsOfUse, forKey: .termsOfUse)
    }
}
