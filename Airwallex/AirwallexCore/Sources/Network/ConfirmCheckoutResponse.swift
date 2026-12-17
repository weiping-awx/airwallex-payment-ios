//
//  ConfirmCheckoutResponse.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// Payload from `POST /api/v1/payer/checkout_sessions/confirm`.
///
/// This is the payment result. It does not include the session fields required by `CheckoutSessionResponse`.
/// Wire keys are camelCase. Unknown keys are ignored.
package struct ConfirmCheckoutResponse: Decodable, Equatable, Sendable {
    /// Whether the checkout has been paid. A value this SDK does not recognize is preserved.
    package enum PaymentStatus: Decodable, Equatable, Sendable, RawRepresentable {
        case unpaid
        case paid
        case noPaymentRequired
        case unknown(String)

        package var rawValue: String {
            switch self {
            case .unpaid: "UNPAID"
            case .paid: "PAID"
            case .noPaymentRequired: "NO_PAYMENT_REQUIRED"
            case .unknown(let value): value
            }
        }

        package init?(rawValue: String) {
            switch rawValue {
            case "UNPAID": self = .unpaid
            case "PAID": self = .paid
            case "NO_PAYMENT_REQUIRED": self = .noPaymentRequired
            default: self = .unknown(rawValue)
            }
        }
    }

    /// Current shopper payable amount.
    package let amount: Decimal?
    /// Current shopper payment currency.
    package let currency: String
    /// `OPEN`, `REQUESTED`, `PENDING`, `COMPLETED`, `CANCELLED`, or `EXPIRED`.
    package let status: CheckoutSessionResponse.Status
    /// Whether the shopper has paid.
    package let paymentStatus: PaymentStatus
    /// Payment Intent state after confirmation. Optional.
    package let paymentIntent: PaymentIntent?
    /// Associated Payment Consent state after confirmation. Optional.
    package let paymentConsent: PaymentConsent?
    /// Unique identifier of the Payment Consent related to this confirmation. Optional.
    package let paymentConsentId: String?

    package init(
        amount: Decimal,
        currency: String,
        status: CheckoutSessionResponse.Status,
        paymentStatus: PaymentStatus,
        paymentIntent: PaymentIntent? = nil,
        paymentConsent: PaymentConsent? = nil,
        paymentConsentId: String? = nil
    ) {
        self.amount = amount
        self.currency = currency
        self.status = status
        self.paymentStatus = paymentStatus
        self.paymentIntent = paymentIntent
        self.paymentConsent = paymentConsent
        self.paymentConsentId = paymentConsentId
    }
}

extension ConfirmCheckoutResponse: PaymentResultResponse {
    package var nextAction: NextAction? {
        paymentIntent?.nextAction ?? paymentConsent?.nextAction
    }

    package var consentId: String? {
        let candidates = [
            paymentConsentId,
            paymentConsent?.id,
            paymentIntent?.latestPaymentAttempt?.paymentConsentId
        ]
        return candidates.compactMap { $0 }.first { !$0.isEmpty }
    }
}
