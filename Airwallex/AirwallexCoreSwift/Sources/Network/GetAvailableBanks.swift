//
//  GetAvailableBanks.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import Foundation

/// `GET /api/v1/pa/config/banks` or `GET /api/v1/payer/checkout_sessions/banks`.
public final class GetAvailableBanksRequest: AWXRequest, APIRequestDescribing {
    /// Selects the checkout-session path, bearer token, and camelCase query names.
    public let isCheckoutSession: Bool
    /// Payment method type whose banks should be listed.
    public let paymentMethodType: String
    /// Shopper country code.
    public let countryCode: String?
    /// Language for display names.
    public let lang: String?

    public init(
        paymentMethodType: String,
        isCheckoutSession: Bool = false,
        countryCode: String? = nil,
        lang: String? = nil
    ) {
        self.paymentMethodType = paymentMethodType
        self.isCheckoutSession = isCheckoutSession
        self.countryCode = countryCode
        self.lang = lang
        super.init()
    }

    package var credential: APICredential {
        isCheckoutSession ? .checkoutToken : .clientSecret
    }

    package var baseURL: APIBaseURL {
        isCheckoutSession ? .checkout : .payment
    }

    public override func path() -> String {
        if isCheckoutSession {
            return "/api/v1/payer/checkout_sessions/banks"
        }
        return "/api/v1/pa/config/banks"
    }

    public override func method() -> AWXHTTPMethod {
        AWXHTTPMethodGET
    }

    public override func responseClass() -> AnyClass? {
        nil
    }

    public override func parameters() -> [AnyHashable: Any]? {
        if isCheckoutSession {
            var parameters: [String: Any] = [
                "paymentMethodType": paymentMethodType,
                "__all_logos": true
            ]
            if let countryCode {
                parameters["countryCode"] = countryCode
            }
            if let lang {
                parameters["lang"] = lang
            }
            return parameters
        }
        var parameters: [String: Any] = [
            "payment_method_type": paymentMethodType,
            "__all_logos": true
        ]
        if let countryCode {
            parameters["country_code"] = countryCode
        }
        if let lang {
            parameters["lang"] = lang
        }
        return parameters
    }
}

/// Paged bank list for a redirect payment method.
public struct GetAvailableBanksResponse: Decodable, Equatable {
    /// Whether another page is available. Decoded and unused by the bank picker.
    public let hasMore: Bool
    /// Banks on this page.
    public let items: [AvailableBank]

    public init(hasMore: Bool = false, items: [AvailableBank] = []) {
        self.hasMore = hasMore
        self.items = items
    }

    private enum CodingKeys: String, CodingKey {
        case hasMore
        case items
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            hasMore: try container.decodeIfPresent(Bool.self, forKey: .hasMore) ?? false,
            items: try container.decodeIfPresent([AvailableBank].self, forKey: .items) ?? []
        )
    }
}

/// One bank, normalized from the payment-intent and checkout-session payloads.
public struct AvailableBank: Decodable, Equatable {
    /// Value submitted for the schema bank field.
    public let name: String
    /// Label shown in the bank list. Nil when the payload omits it.
    public let displayName: String?
    /// PNG logo from `resources.logos.png`. SVG `logo_url` values are ignored.
    public let logoURL: URL?

    public init(name: String, displayName: String? = nil, logoURL: URL? = nil) {
        self.name = name
        self.displayName = displayName
        self.logoURL = logoURL
    }

    private enum CodingKeys: String, CodingKey {
        case name
        case bankName
        case displayName
        case resources
    }

    private struct Resources: Decodable {
        let logos: Logos?

        struct Logos: Decodable {
            let png: URL?
        }
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let bankName = try container.decodeIfPresent(String.self, forKey: .bankName)
        let name = try container.decodeIfPresent(String.self, forKey: .name)
        self.init(
            name: Self.submittedName(bankName: bankName, name: name),
            displayName: try container.decodeIfPresent(String.self, forKey: .displayName),
            logoURL: try container.decodeIfPresent(Resources.self, forKey: .resources)?.logos?.png
        )
    }

    private static func submittedName(bankName: String?, name: String?) -> String {
        if let bankName, !bankName.isEmpty {
            return bankName
        }
        return name ?? ""
    }
}
