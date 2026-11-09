//
//  PaymentIntent.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// PA Payment Intent state returned by `checkout_sessions/confirm`.
public struct PaymentIntent: Decodable, Equatable {
    /// Unique identifier for the Payment Intent.
    public let id: String
    /// Status of the Payment Intent (for example `REQUIRES_PAYMENT_METHOD`, `REQUIRES_CUSTOMER_ACTION`, `PENDING_REVIEW`, `REQUIRES_CAPTURE`, `PENDING`, `SUCCEEDED`, `CANCELLED`).
    public let status: String?
    /// Next action for merchant.
    public let nextAction: NextAction?
    /// Payment amount. This is the order amount you would like to charge your customer.
    public let amount: Decimal?
    /// Base amount before surcharge or FX quote.
    public let baseAmount: Decimal?
    /// Amount currency.
    public let currency: String?
    /// The unique identifier of the Customer who is paying for this Payment Intent.
    public let customerId: String?

    public init(
        id: String,
        status: String? = nil,
        nextAction: NextAction? = nil,
        amount: Decimal? = nil,
        baseAmount: Decimal? = nil,
        currency: String? = nil,
        customerId: String? = nil
    ) {
        self.id = id
        self.status = status
        self.nextAction = nextAction
        self.amount = amount
        self.baseAmount = baseAmount
        self.currency = currency
        self.customerId = customerId
    }
}
