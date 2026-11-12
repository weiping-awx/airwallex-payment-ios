//
//  PaymentAttempt.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// The latest attempt to pay a Payment Intent.
public struct PaymentAttempt: Decodable, Equatable, Sendable {
    /// `latest_payment_attempt.status`. A value this SDK does not recognize is preserved.
    public enum Status: Decodable, Equatable, Sendable, RawRepresentable {
        /// The Payment Attempt has been created upon request.
        case received
        /// The Payment Attempt is waiting for further customer action of authentication, e.g. 3DS verification and QR code scan.
        case authenticationRedirected
        /// The Payment Attempt authorization request has been accepted and is pending the final result from the provider.
        case pendingAuthorization
        /// The Payment Attempt was successfully authorized. It will either be automatically captured or require a manual capture to finalize the payment. Please be aware that capturing the payment is not possible if the Payment Intent status is `PENDING_REVIEW`.
        case authorized
        /// The Payment Attempt has been successfully requested for capture. The payment is complete.
        case captureRequested
        /// The Payment Attempt expired after the allowed payment time. Please create a new Payment Attempt to retry.
        case expired
        /// The Payment Attempt has been cancelled. The previously authorized amount (if any) will be returned to the customer.
        case cancelled
        /// The Payment Attempt has failed. Please create a new Payment Attempt to retry.
        case failed
        /// Airwallex has received the settlement from the provider. We will settle the funds in your wallet.
        case settled
        /// Airwallex has settled the funds in your wallet.
        case paid
        /// A status this SDK does not recognize.
        case unknown(String)

        public var rawValue: String {
            switch self {
            case .received: "RECEIVED"
            case .authenticationRedirected: "AUTHENTICATION_REDIRECTED"
            case .pendingAuthorization: "PENDING_AUTHORIZATION"
            case .authorized: "AUTHORIZED"
            case .captureRequested: "CAPTURE_REQUESTED"
            case .expired: "EXPIRED"
            case .cancelled: "CANCELLED"
            case .failed: "FAILED"
            case .settled: "SETTLED"
            case .paid: "PAID"
            case .unknown(let value): value
            }
        }

        public init?(rawValue: String) {
            switch rawValue {
            case "RECEIVED": self = .received
            case "AUTHENTICATION_REDIRECTED": self = .authenticationRedirected
            case "PENDING_AUTHORIZATION": self = .pendingAuthorization
            case "AUTHORIZED": self = .authorized
            case "CAPTURE_REQUESTED": self = .captureRequested
            case "EXPIRED": self = .expired
            case "CANCELLED": self = .cancelled
            case "FAILED": self = .failed
            case "SETTLED": self = .settled
            case "PAID": self = .paid
            default: self = .unknown(rawValue)
            }
        }
    }

    /// Why an attempt failed.
    public struct FailureDetails: Decodable, Equatable, Sendable {
        /// Processor response carried inside `failure_details.details`.
        public struct Details: Decodable, Equatable, Sendable {
            /// Original response code from the processor.
            public let originalResponseCode: String?
            /// Original response message from the processor.
            public let originalResponseMessage: String?
        }

        /// Airwallex failure code.
        public let code: String
        /// Airwallex failure message.
        public let message: String
        /// Processor-level details, when present.
        public let details: Details?
    }

    /// Attempt id.
    public let id: String
    /// `latest_payment_attempt.status`.
    public let status: Status
    /// Present when the attempt failed.
    public let failureDetails: FailureDetails?
    /// Unique identifier of the Payment Consent related to this attempt.
    public let paymentConsentId: String?
    /// Unique identifier of the Payment Intent this attempt belongs to.
    public let paymentIntentId: String?

    public init(
        id: String,
        status: Status,
        failureDetails: FailureDetails? = nil,
        paymentConsentId: String? = nil,
        paymentIntentId: String? = nil
    ) {
        self.id = id
        self.status = status
        self.failureDetails = failureDetails
        self.paymentConsentId = paymentConsentId
        self.paymentIntentId = paymentIntentId
    }
}
