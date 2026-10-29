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
public struct PaymentConsent: Codable, Equatable, Sendable {
    /// Unique identifier of the Payment Consent.
    public let id: String?
    /// Unique request identifier specified by the merchant.
    public let requestId: String?
    /// Customer ID.
    public let customerId: String?
    /// Saved payment method for this consent.
    public let paymentMethod: PaymentMethod?
    /// Consent status.
    public let status: String?
    /// The party to trigger subsequent payments. One of `merchant`, `customer`.
    public let nextTriggeredBy: NextTriggerBy?
    /// Indicate whether the subsequent payments are scheduled.
    public let merchantTriggerReason: MerchantTriggerReason?
    /// Time at which this Payment Consent was created.
    public let createdAt: String?
    /// Last time at which this Payment Consent was updated.
    public let updatedAt: String?
    /// Payment Consent's client secret.
    public let clientSecret: String?
    /// Next action for consent-only `SETUP` flows.
    public let nextAction: NextAction?

    public init(
        id: String? = nil,
        requestId: String? = nil,
        customerId: String? = nil,
        paymentMethod: PaymentMethod? = nil,
        status: String? = nil,
        nextTriggeredBy: NextTriggerBy? = nil,
        merchantTriggerReason: MerchantTriggerReason? = nil,
        createdAt: String? = nil,
        updatedAt: String? = nil,
        clientSecret: String? = nil,
        nextAction: NextAction? = nil
    ) {
        self.id = id
        self.requestId = requestId
        self.customerId = customerId
        self.paymentMethod = paymentMethod
        self.status = status
        self.nextTriggeredBy = nextTriggeredBy
        self.merchantTriggerReason = merchantTriggerReason
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.clientSecret = clientSecret
        self.nextAction = nextAction
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case requestId
        case customerId
        case paymentMethod
        case status
        case nextTriggeredBy
        case merchantTriggerReason
        case createdAt
        case updatedAt
        case clientSecret
        case nextAction
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try container.decodeIfPresent(String.self, forKey: .id),
            requestId: try container.decodeIfPresent(String.self, forKey: .requestId),
            customerId: try container.decodeIfPresent(String.self, forKey: .customerId),
            paymentMethod: try container.decodeIfPresent(PaymentMethod.self, forKey: .paymentMethod),
            status: try container.decodeIfPresent(String.self, forKey: .status),
            nextTriggeredBy: try? container.decodeIfPresent(NextTriggerBy.self, forKey: .nextTriggeredBy),
            merchantTriggerReason: try? container.decodeIfPresent(MerchantTriggerReason.self, forKey: .merchantTriggerReason),
            createdAt: try container.decodeIfPresent(String.self, forKey: .createdAt),
            updatedAt: try container.decodeIfPresent(String.self, forKey: .updatedAt),
            clientSecret: try container.decodeIfPresent(String.self, forKey: .clientSecret),
            nextAction: try container.decodeIfPresent(NextAction.self, forKey: .nextAction)
        )
    }
}

extension PaymentConsent {
    package init(_ consent: AWXPaymentConsent) {
        self.init(
            id: consent.id.isEmpty ? nil : consent.id,
            requestId: consent.requestId.isEmpty ? nil : consent.requestId,
            customerId: consent.customerId.isEmpty ? nil : consent.customerId,
            paymentMethod: consent.paymentMethod.map(PaymentMethod.init),
            status: consent.status.isEmpty ? nil : consent.status,
            nextTriggeredBy: NextTriggerBy(rawValue: consent.nextTriggeredBy),
            merchantTriggerReason: MerchantTriggerReason(rawValue: consent.merchantTriggerReason),
            createdAt: consent.createdAt.isEmpty ? nil : consent.createdAt,
            updatedAt: consent.updatedAt.isEmpty ? nil : consent.updatedAt,
            clientSecret: consent.clientSecret.isEmpty ? nil : consent.clientSecret
        )
    }
}
