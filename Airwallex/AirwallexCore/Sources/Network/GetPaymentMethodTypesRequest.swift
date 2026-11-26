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
    public var active = true
    /// Page number starting from 0.
    public var pageNum = 0
    /// Number of methods per page. Defaults to 20.
    public var pageSize = 20
    /// Currency the shopper pays in.
    public var transactionCurrency: String?
    /// `oneoff` or `recurring`.
    public var transactionMode: TransactionMode?
    /// Shopper country code.
    public var countryCode: String?
    /// Ask the API to include logos and the schema flag. Defaults to `true`.
    public var resources = true
    /// Language for display names.
    public var lang: String?
    /// This list API still expects the legacy `inapp` flow. `mobile_app` is rejected until the API accepts it.
    private let flow = "inapp"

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
