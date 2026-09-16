//
//  WeChatPaySDKResponse.swift
//  AirwallexWeChatPay
//
//  Created by Weiping Li on 15/9/26.
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

struct WeChatPaySDKResponse: Decodable {
    let appId: String?
    let timeStamp: UInt32
    let nonceStr: String
    let prepayId: String
    let partnerId: String
    let package: String
    let sign: String

    init(payload: [AnyHashable: Any]?) throws {
        guard let payload else {
            throw DecodingError.valueNotFound(
                [AnyHashable: Any].self,
                DecodingError.Context(codingPath: [], debugDescription: "Missing WeChat Pay payload.")
            )
        }
        guard JSONSerialization.isValidJSONObject(payload) else {
            throw DecodingError.dataCorrupted(
                DecodingError.Context(codingPath: [], debugDescription: "WeChat Pay payload is not a valid JSON object.")
            )
        }
        let data = try JSONSerialization.data(withJSONObject: payload)
        self = try JSONDecoder().decode(Self.self, from: data)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        appId = try container.decodeIfPresent(String.self, forKey: .appId)
        timeStamp = try container.decodeIfPresent(FlexibleUInt32.self, forKey: .timeStamp)?.value ?? 0
        nonceStr = try container.decodeIfPresent(String.self, forKey: .nonceStr) ?? ""
        prepayId = try container.decodeIfPresent(String.self, forKey: .prepayId) ?? ""
        partnerId = try container.decodeIfPresent(String.self, forKey: .partnerId) ?? ""
        package = try container.decodeIfPresent(String.self, forKey: .package) ?? ""
        sign = try container.decodeIfPresent(String.self, forKey: .sign) ?? ""
    }

    /// Demo/mock flow uses a URL in `prepayId` instead of a WeChat prepay id.
    var mockURL: URL? {
        guard let url = URL(string: prepayId), url.scheme != nil, url.host != nil else {
            return nil
        }
        return url
    }

    private enum CodingKeys: String, CodingKey {
        case appId
        case timeStamp
        case nonceStr
        case prepayId
        case partnerId
        case `package`
        case sign
    }
}

/// WeChat payloads send `timeStamp` as a string or a number.
private struct FlexibleUInt32: Decodable {
    let value: UInt32

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let value = try? container.decode(UInt32.self) {
            self.value = value
        } else if let string = try? container.decode(String.self), let value = UInt32(string) {
            self.value = value
        } else {
            throw DecodingError.typeMismatch(
                UInt32.self,
                DecodingError.Context(
                    codingPath: decoder.codingPath,
                    debugDescription: "Expected UInt32 or numeric string."
                )
            )
        }
    }
}
