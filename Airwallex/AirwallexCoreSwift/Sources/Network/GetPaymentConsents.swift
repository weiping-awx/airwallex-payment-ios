//
//  GetPaymentConsents.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import Foundation

/// `GET /api/v1/pa/payment_consents`.
public class GetPaymentConsentsRequest: AWXRequest {
    /// Customer whose consents should be listed.
    public let customerId: String
    /// Consent status filter, for example `VERIFIED`.
    public var status: String?
    /// `customer` or `merchant`.
    public var nextTriggeredBy: String?
    /// Merchant trigger reason. One of `scheduled`, `unscheduled`, or `installments`.
    public var merchantTriggerReason: String?
    /// Page number starting from 0.
    public var pageNum = 0
    /// Number of consents per page. Defaults to 20.
    public var pageSize = 20

    public init(customerId: String) {
        self.customerId = customerId
        super.init()
    }

    public override func path() -> String {
        "/api/v1/pa/payment_consents"
    }

    public override func method() -> AWXHTTPMethod {
        AWXHTTPMethodGET
    }

    public override func responseClass() -> AnyClass? {
        nil
    }

    public override func parameters() -> [AnyHashable: Any]? {
        var parameters: [String: Any] = [
            "customer_id": customerId,
            "page_num": pageNum,
            "page_size": pageSize
        ]
        if let status {
            parameters["status"] = status
        }
        if let nextTriggeredBy {
            parameters["next_triggered_by"] = nextTriggeredBy
        }
        if let merchantTriggerReason {
            parameters["merchant_trigger_reason"] = merchantTriggerReason
        }
        return parameters
    }
}

/// `POST /api/v1/pa/payment_consents/{id}/disable`.
public final class DisablePaymentConsentRequest: AWXRequest {
    /// Consent to disable.
    public let id: String

    public init(id: String) {
        self.id = id
        super.init()
    }

    public override func path() -> String {
        "/api/v1/pa/payment_consents/\(id)/disable"
    }

    public override func method() -> AWXHTTPMethod {
        AWXHTTPMethodPOST
    }

    public override func responseClass() -> AnyClass? {
        nil
    }

    public override func parameters() -> [AnyHashable: Any]? {
        ["request_id": requestId]
    }
}
