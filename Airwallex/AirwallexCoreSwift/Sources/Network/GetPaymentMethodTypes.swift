//
//  GetPaymentMethodTypes.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import Foundation

/// `GET /api/v1/pa/config/payment_method_types`.
public class GetPaymentMethodTypesRequest: AWXRequest {
    /// Whether to return only active methods. Defaults to `true`.
    public var active = true
    /// Page number starting from 0.
    public var pageNum = 0
    /// Number of methods per page. Defaults to 10.
    public var pageSize = 10
    /// Currency the shopper pays in.
    public var transactionCurrency: String?
    /// `oneoff` or `recurring`.
    public var transactionMode: String?
    /// Shopper country code.
    public var countryCode: String?
    /// Ask the API to include logos and the schema flag. Defaults to `true`.
    public var resources = true
    /// Language for display names.
    public var lang: String?
    /// This list API still expects the legacy `inapp` flow. `mobile_app` is rejected until the API accepts it.
    private let flow = "inapp"

    public override func path() -> String {
        "/api/v1/pa/config/payment_method_types"
    }

    public override func method() -> AWXHTTPMethod {
        AWXHTTPMethodGET
    }

    public override func responseClass() -> AnyClass? {
        nil
    }

    public override func parameters() -> [AnyHashable: Any]? {
        var parameters: [String: Any] = [
            "active": active,
            "page_num": pageNum,
            "page_size": pageSize,
            "flow": flow
        ]
        if let transactionCurrency {
            parameters["transaction_currency"] = transactionCurrency
        }
        if let transactionMode {
            parameters["transaction_mode"] = transactionMode
        }
        if let countryCode {
            parameters["country_code"] = countryCode
        }
        if resources {
            parameters["__resources"] = true
        }
        if let lang {
            parameters["lang"] = lang
        }
        return parameters
    }
}

/// Paged catalog of payment method types.
public struct GetPaymentMethodTypesResponse: Decodable, Equatable {
    /// Whether another page is available.
    public let hasMore: Bool
    /// Methods on this page.
    public let items: [PaymentMethodTypeConfig]

    public init(hasMore: Bool = false, items: [PaymentMethodTypeConfig] = []) {
        self.hasMore = hasMore
        self.items = items
    }
}
