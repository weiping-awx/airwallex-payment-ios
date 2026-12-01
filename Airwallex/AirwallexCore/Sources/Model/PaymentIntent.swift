//
//  PaymentIntent.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// PA Payment Intent state returned by payment-intent and checkout confirm responses.
public struct PaymentIntent: Decodable, Equatable, Sendable {
    /// Payment Intent status.
    ///
    /// This list is not exhaustive. A value this SDK does not recognize is preserved as `unknown`.
    public enum Status: Decodable, Equatable, Sendable, RawRepresentable {
        /// The Payment Intent is waiting for the confirm request. This status is returned right after the Payment Intent is created or the previous Payment Attempt has failed or expired.
        case requiresPaymentMethod
        /// The Payment Intent is waiting for further customer action of authentication, e.g. 3DS verification and QR code scan. Please check the `next_action`.
        case requiresCustomerAction
        /// The merchant needs to complete the next action.
        case requiresMerchantAction
        /// The Payment Intent is waiting for your capture to complete the payment.
        case requiresCapture
        /// The Payment Intent was successfully authorized, but it is currently under review for risk compliance.
        case pendingReview
        /// The Payment Intent is pending the final result from the provider. No further action is required.
        case pending
        /// The Payment Intent has succeeded. The payment is complete.
        case succeeded
        /// The Payment Intent has been canceled by your request. The payment is closed.
        case cancelled
        /// A status this SDK does not recognize.
        case unknown(String)

        public var rawValue: String {
            switch self {
            case .requiresPaymentMethod: "REQUIRES_PAYMENT_METHOD"
            case .requiresCustomerAction: "REQUIRES_CUSTOMER_ACTION"
            case .requiresMerchantAction: "REQUIRES_MERCHANT_ACTION"
            case .requiresCapture: "REQUIRES_CAPTURE"
            case .pendingReview: "PENDING_REVIEW"
            case .pending: "PENDING"
            case .succeeded: "SUCCEEDED"
            case .cancelled: "CANCELLED"
            case .unknown(let value): value
            }
        }

        public init?(rawValue: String) {
            switch rawValue {
            case "REQUIRES_PAYMENT_METHOD": self = .requiresPaymentMethod
            case "REQUIRES_CUSTOMER_ACTION": self = .requiresCustomerAction
            case "REQUIRES_MERCHANT_ACTION": self = .requiresMerchantAction
            case "REQUIRES_CAPTURE": self = .requiresCapture
            case "PENDING_REVIEW": self = .pendingReview
            case "PENDING": self = .pending
            case "SUCCEEDED": self = .succeeded
            case "CANCELLED": self = .cancelled
            default: self = .unknown(rawValue)
            }
        }
    }

    /// Unique identifier for the Payment Intent.
    public let id: String
    /// Payment Intent status. This list is not exhaustive.
    public let status: Status
    /// Next action for merchant.
    public let nextAction: NextAction?
    /// The latest payment attempt. Used when polling for a terminal attempt status.
    public let latestPaymentAttempt: PaymentAttempt?
    /// Payment amount. This is the order amount you would like to charge your customer.
    public let amount: Decimal?
    /// Amount currency.
    public let currency: String?
    /// The unique identifier of the Customer who is paying for this Payment Intent.
    public let customerId: String?
    /// Client secret for browser or app.
    public let clientSecret: String?
    /// Unique identifier of the Payment Consent related to this Payment Intent.
    public let paymentConsentId: String?
    /// Descriptor that will display to the customer on their bank statement. Maximum length is 32.
    public let descriptor: String?

    public init(
        id: String,
        status: Status,
        nextAction: NextAction? = nil,
        latestPaymentAttempt: PaymentAttempt? = nil,
        amount: Decimal? = nil,
        currency: String? = nil,
        customerId: String? = nil,
        clientSecret: String? = nil,
        paymentConsentId: String? = nil,
        descriptor: String? = nil
    ) {
        self.id = id
        self.status = status
        self.nextAction = nextAction
        self.latestPaymentAttempt = latestPaymentAttempt
        self.amount = amount
        self.currency = currency
        self.customerId = customerId
        self.clientSecret = clientSecret
        self.paymentConsentId = paymentConsentId
        self.descriptor = descriptor
    }
}
