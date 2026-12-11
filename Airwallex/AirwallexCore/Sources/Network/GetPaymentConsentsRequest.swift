//
//  GetPaymentConsentsRequest.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// `GET /api/v1/pa/payment_consents`.
public final class GetPaymentConsentsRequest: APIRequest, Encodable {
    /// Customer whose consents should be listed.
    public let customerId: String
    /// Consent status filter, for example `.verified`.
    public let status: PaymentConsent.Status?
    /// `customer` or `merchant`.
    public let nextTriggeredBy: NextTriggerBy?
    /// Merchant trigger reason. One of `scheduled`, `unscheduled`, or `installments`.
    public let merchantTriggerReason: MerchantTriggerReason?
    /// Page number starting from 0.
    public let pageNum: Int
    /// Number of consents per page. Defaults to 20.
    public let pageSize: Int

    public init(
        customerId: String,
        status: PaymentConsent.Status? = nil,
        nextTriggeredBy: NextTriggerBy? = nil,
        merchantTriggerReason: MerchantTriggerReason? = nil,
        pageNum: Int = 0,
        pageSize: Int = 20
    ) {
        self.customerId = customerId
        self.status = status
        self.nextTriggeredBy = nextTriggeredBy
        self.merchantTriggerReason = merchantTriggerReason
        self.pageNum = pageNum
        self.pageSize = pageSize
        super.init()
    }

    package override var path: String {
        "/api/v1/pa/payment_consents"
    }

    package override var keyEncodingStrategy: JSONEncoder.KeyEncodingStrategy { .convertToSnakeCase }

    package override var keyDecodingStrategy: JSONDecoder.KeyDecodingStrategy { .convertFromSnakeCase }

    package override var payload: (any Encodable)? { self }
}

/// `POST /api/v1/pa/payment_consents/{id}/disable`.
public final class DisablePaymentConsentRequest: APIRequest, Encodable, IdentifiableRequest {
    /// Consent to disable.
    public let id: String

    /// Unique identifier for the request.
    public let requestId: String

    public init(
        id: String,
        requestId: String = UUID().uuidString
    ) {
        self.id = id
        self.requestId = requestId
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
