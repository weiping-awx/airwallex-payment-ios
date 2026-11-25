//
//  GetPaymentConsentsRequest.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// `GET /api/v1/pa/payment_consents`.
public class GetPaymentConsentsRequest: APIRequest, Encodable {
    /// Customer whose consents should be listed.
    public let customerId: String
    /// Consent status filter, for example `VERIFIED`.
    public var status: String?
    /// `customer` or `merchant`.
    public var nextTriggeredBy: NextTriggerBy?
    /// Merchant trigger reason. One of `scheduled`, `unscheduled`, or `installments`.
    public var merchantTriggerReason: MerchantTriggerReason?
    /// Page number starting from 0.
    public var pageNum = 0
    /// Number of consents per page. Defaults to 20.
    public var pageSize = 20

    public init(customerId: String) {
        self.customerId = customerId
        super.init()
    }

    package override var path: String {
        "/api/v1/pa/payment_consents"
    }

    package override var keyEncodingStrategy: JSONEncoder.KeyEncodingStrategy { .convertToSnakeCase }

    package override var keyDecodingStrategy: JSONDecoder.KeyDecodingStrategy { .convertFromSnakeCase }

    package override var payload: (any Encodable)? { self }

    private enum CodingKeys: String, CodingKey {
        case customerId
        case status
        case nextTriggeredBy
        case merchantTriggerReason
        case pageNum
        case pageSize
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(customerId, forKey: .customerId)
        try container.encodeIfPresent(status, forKey: .status)
        try container.encodeIfPresent(nextTriggeredBy, forKey: .nextTriggeredBy)
        if let merchantTriggerReason, merchantTriggerReason != .undefined {
            try container.encode(merchantTriggerReason, forKey: .merchantTriggerReason)
        }
        try container.encode(pageNum, forKey: .pageNum)
        try container.encode(pageSize, forKey: .pageSize)
    }
}

/// `POST /api/v1/pa/payment_consents/{id}/disable`.
public final class DisablePaymentConsentRequest: APIRequest, Encodable, IdentifiableRequest {
    /// Consent to disable.
    public let id: String

    /// Unique identifier for the request.
    public var requestId = UUID().uuidString

    public init(id: String) {
        self.id = id
        super.init()
    }

    package override var path: String {
        "/api/v1/pa/payment_consents/\(id)/disable"
    }

    package override var method: HTTPMethod { .post }

    package override var keyEncodingStrategy: JSONEncoder.KeyEncodingStrategy { .convertToSnakeCase }

    package override var keyDecodingStrategy: JSONDecoder.KeyDecodingStrategy { .convertFromSnakeCase }

    package override var payload: (any Encodable)? { self }

    private enum CodingKeys: String, CodingKey {
        case requestId
    }
}
