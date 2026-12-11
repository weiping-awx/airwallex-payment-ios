//
//  GetPaymentMethodTypesRequest.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// `GET /api/v1/pa/config/payment_method_types`.
public final class GetPaymentMethodTypesRequest: APIRequest {
    /// Whether to return only active methods. Defaults to `true`.
    public let active: Bool
    /// Page number starting from 0.
    public let pageNum: Int
    /// Number of methods per page. Defaults to 20.
    public let pageSize: Int
    /// Currency the shopper pays in.
    public let transactionCurrency: String?
    /// `oneoff` or `recurring`.
    public let transactionMode: TransactionMode?
    /// Shopper country code.
    public let countryCode: String?
    /// Ask the API to include logos and the schema flag. Defaults to `true`.
    public let resources: Bool
    /// Language for display names.
    public let lang: String?
    /// This list API still expects the legacy `inapp` flow. `mobile_app` is rejected until the API accepts it.
    private let flow = "inapp"

    public init(
        active: Bool = true,
        pageNum: Int = 0,
        pageSize: Int = 20,
        transactionCurrency: String? = nil,
        transactionMode: TransactionMode? = nil,
        countryCode: String? = nil,
        resources: Bool = true,
        lang: String? = nil
    ) {
        self.active = active
        self.pageNum = pageNum
        self.pageSize = pageSize
        self.transactionCurrency = transactionCurrency
        self.transactionMode = transactionMode
        self.countryCode = countryCode
        self.resources = resources
        self.lang = lang
        super.init()
    }

    package override var path: String {
        "/api/v1/pa/config/payment_method_types"
    }

    package override var keyEncodingStrategy: JSONEncoder.KeyEncodingStrategy { .convertToSnakeCase }

    package override var keyDecodingStrategy: JSONDecoder.KeyDecodingStrategy { .convertFromSnakeCase }

    package override var payload: (any Encodable)? {
        Query(
            active: active,
            pageNum: pageNum,
            pageSize: pageSize,
            flow: flow,
            transactionCurrency: transactionCurrency,
            transactionMode: transactionMode,
            countryCode: countryCode,
            resources: resources ? true : nil,
            lang: lang
        )
    }

    private struct Query: Encodable {
        let active: Bool
        let pageNum: Int
        let pageSize: Int
        let flow: String
        let transactionCurrency: String?
        let transactionMode: TransactionMode?
        let countryCode: String?
        let resources: Bool?
        let lang: String?

        private enum CodingKeys: String, CodingKey {
            case active
            case pageNum
            case pageSize
            case flow
            case transactionCurrency
            case transactionMode
            case countryCode
            case resources = "__resources"
            case lang
        }
    }
}
