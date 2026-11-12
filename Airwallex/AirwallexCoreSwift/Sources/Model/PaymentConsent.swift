//
//  PaymentConsent.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import Foundation

/// One saved or confirmed Payment Consent.
///
/// Fields match what checkout returns for a consent the client uses.
public struct PaymentConsent: Codable, Equatable, Sendable {
    /// Lifecycle of a Payment Consent. A value this SDK does not recognize is preserved.
    public enum Status: Codable, Equatable, Sendable, RawRepresentable {
        /// Populate `payment_method` when calling verify. Returned when `payment_method` is null, or verification failed and a different payment method should be provided.
        case requiresPaymentMethod
        /// Pending customer action. See `next_action` for details.
        case requiresCustomerAction
        /// The mandate has been submitted. Only for `bacs_direct_debit`. Wait for the final result: `DISABLED` if rejected, or `VERIFIED` if accepted.
        case pending
        /// The active mandate has been paused. Only for `payto`, and only from `VERIFIED`. Becomes `DISABLED` if canceled, or `VERIFIED` if resumed.
        case paused
        /// The Payment Consent has been verified and can be used for subsequent payments.
        case verified
        /// The Payment Consent is disabled and cannot be verified again.
        case disabled
        /// A status this SDK does not recognize.
        case unknown(String)

        public var rawValue: String {
            switch self {
            case .requiresPaymentMethod: "REQUIRES_PAYMENT_METHOD"
            case .requiresCustomerAction: "REQUIRES_CUSTOMER_ACTION"
            case .pending: "PENDING"
            case .paused: "PAUSED"
            case .verified: "VERIFIED"
            case .disabled: "DISABLED"
            case .unknown(let value): value
            }
        }

        public init?(rawValue: String) {
            switch rawValue {
            case "REQUIRES_PAYMENT_METHOD": self = .requiresPaymentMethod
            case "REQUIRES_CUSTOMER_ACTION": self = .requiresCustomerAction
            case "PENDING": self = .pending
            case "PAUSED": self = .paused
            case "VERIFIED": self = .verified
            case "DISABLED": self = .disabled
            default: self = .unknown(rawValue)
            }
        }
    }

    /// Unique identifier of the Payment Consent.
    public let id: String
    /// Saved payment method for this consent.
    public let paymentMethod: PaymentMethod?
    /// Consent status.
    public let status: Status
    /// The party to trigger subsequent payments. One of `merchant`, `customer`.
    public let nextTriggeredBy: NextTriggerBy
    /// Next action for a confirmation that still needs shopper action.
    public let nextAction: NextAction?
    /// Customer who owns this consent.
    public let customerId: String?
    /// Client secret for this consent.
    public let clientSecret: String?
    /// Time the consent was created, as returned by the API.
    public let createdAt: String?
    /// Time the consent was last updated, as returned by the API.
    public let updatedAt: String?
    /// Why the merchant triggers the next payment. Present for merchant-triggered consents.
    public let merchantTriggerReason: MerchantTriggerReason?

    public init(
        id: String,
        paymentMethod: PaymentMethod? = nil,
        status: Status = .unknown(""),
        nextTriggeredBy: NextTriggerBy = .customer,
        nextAction: NextAction? = nil,
        customerId: String? = nil,
        clientSecret: String? = nil,
        createdAt: String? = nil,
        updatedAt: String? = nil,
        merchantTriggerReason: MerchantTriggerReason? = nil
    ) {
        self.id = id
        self.paymentMethod = paymentMethod
        self.status = status
        self.nextTriggeredBy = nextTriggeredBy
        self.nextAction = nextAction
        self.customerId = customerId
        self.clientSecret = clientSecret
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.merchantTriggerReason = merchantTriggerReason
    }
}

extension PaymentConsent {
    package var isCITConsent: Bool {
        nextTriggeredBy == .customer
    }

    package var isMITConsent: Bool {
        nextTriggeredBy == .merchant
    }

    package func withCardCVC(_ cvc: String) -> PaymentConsent {
        guard let paymentMethod, let card = paymentMethod.card else { return self }
        return PaymentConsent(
            id: id,
            paymentMethod: PaymentMethod(
                type: paymentMethod.type,
                id: paymentMethod.id,
                card: card.withCVC(cvc),
                additionalParams: paymentMethod.additionalParams
            ),
            status: status,
            nextTriggeredBy: nextTriggeredBy,
            nextAction: nextAction,
            customerId: customerId,
            clientSecret: clientSecret,
            createdAt: createdAt,
            updatedAt: updatedAt,
            merchantTriggerReason: merchantTriggerReason
        )
    }

    package func makePaymentConsent() -> AWXPaymentConsent {
        let value = AWXPaymentConsent()
        value.id = id
        value.status = status.rawValue
        value.nextTriggeredBy = nextTriggeredBy.rawValue
        value.paymentMethod = paymentMethod?.makePaymentMethod()
        if let customerId {
            value.customerId = customerId
        }
        if let clientSecret {
            value.clientSecret = clientSecret
        }
        if let createdAt {
            value.createdAt = createdAt
        }
        if let updatedAt {
            value.updatedAt = updatedAt
        }
        if let merchantTriggerReason {
            value.merchantTriggerReason = merchantTriggerReason.rawValue
        }
        return value
    }

    package init(_ consent: AWXPaymentConsent) {
        self.init(
            id: consent.id,
            paymentMethod: consent.paymentMethod.map(PaymentMethod.init),
            status: Status(rawValue: consent.status) ?? .unknown(""),
            nextTriggeredBy: NextTriggerBy(rawValue: consent.nextTriggeredBy) ?? .customer,
            customerId: Self.present(consent.customerId),
            clientSecret: Self.present(consent.clientSecret),
            createdAt: Self.present(consent.createdAt),
            updatedAt: Self.present(consent.updatedAt),
            merchantTriggerReason: MerchantTriggerReason(rawValue: consent.merchantTriggerReason)
        )
    }

    private static func present(_ value: String?) -> String? {
        guard let value, !value.isEmpty else { return nil }
        return value
    }
}
