//
//  WeChatPaySDKResponseTests.swift
//  AirwallexWeChatPayTests
//
//  Created by Weiping Li on 16/9/26.
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexWeChatPay
import XCTest

class WeChatPaySDKResponseTests: XCTestCase {

    func testInitDecodesStringTimestamp() throws {
        let response = try WeChatPaySDKResponse(payload: payload(timeStamp: "1710000000"))

        XCTAssertEqual(response.appId, "wx123")
        XCTAssertEqual(response.timeStamp, 1_710_000_000)
        XCTAssertEqual(response.nonceStr, "nonce")
        XCTAssertEqual(response.prepayId, "wx_prepay")
        XCTAssertEqual(response.partnerId, "190000")
        XCTAssertEqual(response.package, "Sign=WXPay")
        XCTAssertEqual(response.sign, "ABCD")
        XCTAssertNil(response.mockURL)
    }

    func testInitDecodesNumericTimestamp() throws {
        let response = try WeChatPaySDKResponse(payload: payload(timeStamp: 1_710_000_000))

        XCTAssertEqual(response.timeStamp, 1_710_000_000)
        XCTAssertEqual(response.prepayId, "wx_prepay")
    }

    func testInitDefaultsMissingFields() throws {
        let response = try WeChatPaySDKResponse(payload: [:])

        XCTAssertNil(response.appId)
        XCTAssertEqual(response.timeStamp, 0)
        XCTAssertEqual(response.nonceStr, "")
        XCTAssertEqual(response.prepayId, "")
        XCTAssertEqual(response.partnerId, "")
        XCTAssertEqual(response.package, "")
        XCTAssertEqual(response.sign, "")
        XCTAssertNil(response.mockURL)
    }

    func testInitThrowsWhenPayloadIsMissing() {
        XCTAssertThrowsError(try WeChatPaySDKResponse(payload: nil)) { error in
            guard case DecodingError.valueNotFound = error else {
                XCTFail("Expected valueNotFound, got \(error)")
                return
            }
        }
    }

    func testInitThrowsWhenPayloadIsNotValidJSON() {
        XCTAssertThrowsError(try WeChatPaySDKResponse(payload: ["appId": NotJSON()])) { error in
            guard case DecodingError.dataCorrupted = error else {
                XCTFail("Expected dataCorrupted, got \(error)")
                return
            }
        }
    }

    func testInitThrowsWhenTimestampIsInvalid() {
        XCTAssertThrowsError(try WeChatPaySDKResponse(payload: payload(timeStamp: "not-a-number")))
    }

    func testMockURLWhenPrepayIdIsHTTPURL() throws {
        let response = try WeChatPaySDKResponse(
            payload: payload(prepayId: "https://pci-api.airwallex.com/mock/wechat")
        )

        XCTAssertEqual(response.mockURL?.absoluteString, "https://pci-api.airwallex.com/mock/wechat")
    }

    func testMockURLNilWhenPrepayIdIsNotAURL() throws {
        let response = try WeChatPaySDKResponse(payload: payload(prepayId: "wx2014102720093957073447a41515"))

        XCTAssertNil(response.mockURL)
    }
}

private final class NotJSON {}

private func payload(
    appId: String = "wx123",
    timeStamp: Any = "1710000000",
    nonceStr: String = "nonce",
    prepayId: String = "wx_prepay",
    partnerId: String = "190000",
    package: String = "Sign=WXPay",
    sign: String = "ABCD"
) -> [String: Any] {
    [
        "appId": appId,
        "timeStamp": timeStamp,
        "nonceStr": nonceStr,
        "prepayId": prepayId,
        "partnerId": partnerId,
        "package": package,
        "sign": sign
    ]
}
