//
//  ConfirmCheckoutResponse.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation
#if canImport(AirwallexCore)
import AirwallexCore
#endif

/// Payload from `POST /api/v1/payer/checkout_sessions/confirm`.
///
/// This is the payment result. It does not include the session fields required by `CheckoutSessionResponse`.
/// Wire keys are camelCase. Unknown keys are ignored.
public struct ConfirmCheckoutResponse: Decodable, Equatable {
    /// Whether the checkout has been paid. A value this SDK does not recognize is preserved.
    public enum PaymentStatus: Decodable, Equatable, Sendable, RawRepresentable {
        case unpaid
        case paid
        case unknown(String)

        public var rawValue: String {
            switch self {
            case .unpaid: "UNPAID"
            case .paid: "PAID"
            case .unknown(let value): value
            }
        }

        public init?(rawValue: String) {
            switch rawValue {
            case "UNPAID": self = .unpaid
            case "PAID": self = .paid
            default: self = .unknown(rawValue)
            }
        }
    }

    /// Current shopper payable amount.
    public let amount: Decimal
    /// Current shopper payment currency.
    public let currency: String
    /// `OPEN`, `REQUESTED`, `PENDING`, `COMPLETED`, `CANCELLED`, or `EXPIRED`.
    public let status: CheckoutSessionResponse.Status
    /// Whether the shopper has paid.
    public let paymentStatus: PaymentStatus
    /// Payment Intent state after confirmation. Optional.
    public let paymentIntent: PaymentIntent?
    /// Associated Payment Consent state after confirmation. Optional.
    public let paymentConsent: PaymentConsent?
    /// Unique identifier of the Payment Consent related to this confirmation. Optional.
    public let paymentConsentId: String?

    public init(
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
    package var nextAction: AWXConfirmPaymentNextAction? {
        (paymentIntent?.nextAction ?? paymentConsent?.nextAction)?.confirmPaymentNextAction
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
