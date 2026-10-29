//
//  NextAction.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import Foundation

/// Next action for merchant.
public struct NextAction: Codable, Equatable, @unchecked Sendable {
    /// Type of next action. One of `render_qrcode`, `call_sdk`, `redirect`, `redirect_iframe`, `request_pin`.
    public let type: String
    /// The redirect url.
    public let url: String?
    /// Fallback url to redirect the shopper to the web page if the redirection to the app fails. Returned only if the flow is `mobile_app`.
    public let fallbackUrl: String?
    /// The redirect method if the action type is `redirect`. One of `GET`, `POST`.
    public let method: String?
    /// Stage. Optional.
    public let stage: String?
    /// The additional data that can be used to complete this action.
    public let data: [String: Any]?
    /// QR Code text representation if the action type is `render_qrcode`, only applicable to `wechatpay`, `alipaycn`, `alipayhk`, `kakaopay`, `gcash`, `tng`, `truemoney`, `rabbit_line_pay`, `fps`.
    public let qrcode: String?

    public init(
        type: String,
        url: String? = nil,
        fallbackUrl: String? = nil,
        method: String? = nil,
        stage: String? = nil,
        data: [String: Any]? = nil,
        qrcode: String? = nil
    ) {
        self.type = type
        self.url = url
        self.fallbackUrl = fallbackUrl
        self.method = method
        self.stage = stage
        self.data = data
        self.qrcode = qrcode
    }

    private enum CodingKeys: String, CodingKey {
        case type
        case url
        case fallbackUrl
        case method
        case stage
        case data
        case qrcode
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        type = try container.decode(String.self, forKey: .type)
        url = try container.decodeIfPresent(String.self, forKey: .url)
        fallbackUrl = try container.decodeIfPresent(String.self, forKey: .fallbackUrl)
        method = try container.decodeIfPresent(String.self, forKey: .method)
        stage = try container.decodeIfPresent(String.self, forKey: .stage)
        let decodedData = try container.decodeIfPresent([String: JSONValue].self, forKey: .data)
        data = decodedData?.mapValues(\.rawValue)
        qrcode = try container.decodeIfPresent(String.self, forKey: .qrcode)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(type, forKey: .type)
        try container.encodeIfPresent(url, forKey: .url)
        try container.encodeIfPresent(fallbackUrl, forKey: .fallbackUrl)
        try container.encodeIfPresent(method, forKey: .method)
        try container.encodeIfPresent(stage, forKey: .stage)
        if let data, case .object(let dict) = JSONValue(any: data) {
            try container.encode(dict, forKey: .data)
        }
        try container.encodeIfPresent(qrcode, forKey: .qrcode)
    }

    public static func == (lhs: NextAction, rhs: NextAction) -> Bool {
        lhs.type == rhs.type
            && lhs.url == rhs.url
            && lhs.fallbackUrl == rhs.fallbackUrl
            && lhs.method == rhs.method
            && lhs.stage == rhs.stage
            && lhs.qrcode == rhs.qrcode
            && lhs.data.flatMap(JSONValue.init(any:)) == rhs.data.flatMap(JSONValue.init(any:))
    }
}

extension NextAction {
    package var confirmPaymentNextAction: AWXConfirmPaymentNextAction? {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        guard let encoded = try? encoder.encode(self),
              let json = try? JSONSerialization.jsonObject(with: encoded) as? [AnyHashable: Any] else {
            return nil
        }
        return AWXConfirmPaymentNextAction.decode(fromJSON: json) as? AWXConfirmPaymentNextAction
    }
}
