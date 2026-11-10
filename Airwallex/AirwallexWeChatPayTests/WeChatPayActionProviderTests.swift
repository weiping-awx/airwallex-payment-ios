//
//  WeChatPayActionProviderTests.swift
//  AirwallexWeChatPayTests
//
//  Created by Weiping Li on 16/9/26.
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
import AirwallexCoreSwift
@testable import AirwallexWeChatPay
import WechatOpenSDKDynamic
import XCTest

@MainActor
class WeChatPayActionProviderTests: XCTestCase {

    private var provider: WeChatPayActionProvider!

    override func setUpWithError() throws {
        try super.setUpWithError()
        let session = Session(
            paymentIntent: PaymentIntent(id: "int_test", status: .requiresPaymentMethod, clientSecret: "client_secret"),
            countryCode: "AU",
            returnURL: "https://example.com/return"
        )
        provider = WeChatPayActionProvider(
            context: PaymentContext(
                session: session,
                hostViewController: nil
            )
        )
    }

    override func tearDown() {
        provider = nil
        super.tearDown()
    }

    func testHandleNextActionMockURLSuccess() async {
        var fetched: [URL] = []
        provider.fetchMockURL = { url in
            fetched.append(url)
        }

        let result = await provider.handleNextAction(
            nextAction(prepayId: "https://pci-api.airwallex.com/mock/wechat")
        )

        XCTAssertEqual(fetched.map(\.absoluteString), ["https://pci-api.airwallex.com/mock/wechat"])
        XCTAssertTrue(result.isSuccess)
        XCTAssertNil(result.consentId)
        XCTAssertNil(result.error)
    }

    func testHandleNextActionMockURLFailure() async {
        provider.fetchMockURL = { _ in
            throw URLError(.notConnectedToInternet)
        }

        let result = await provider.handleNextAction(
            nextAction(prepayId: "https://pci-api.airwallex.com/mock/wechat")
        )

        XCTAssertTrue(result.isFailure)
        XCTAssertEqual((result.error as? URLError)?.code, .notConnectedToInternet)
    }

    func testHandleNextActionSendPayRequestInProgress() async {
        var sent: [PayReq] = []
        provider.sendPayRequest = { request in
            sent.append(request)
            return true
        }

        let result = await provider.handleNextAction(nextAction())

        XCTAssertTrue(result.isInProgress)
        XCTAssertNil(result.error)
        XCTAssertEqual(sent.count, 1)
        XCTAssertEqual(sent.first?.partnerId, "190000")
        XCTAssertEqual(sent.first?.prepayId, "wx_prepay")
        XCTAssertEqual(sent.first?.package, "Sign=WXPay")
        XCTAssertEqual(sent.first?.nonceStr, "nonce")
        XCTAssertEqual(sent.first?.timeStamp, 1_710_000_000)
        XCTAssertEqual(sent.first?.sign, "ABCD")
    }

    func testHandleNextActionSendPayRequestFailure() async {
        provider.sendPayRequest = { _ in false }

        let result = await provider.handleNextAction(nextAction())

        XCTAssertTrue(result.isFailure)
        XCTAssertEqual((result.error as NSError?)?.domain, AWXSDKErrorDomain)
        XCTAssertEqual((result.error as NSError?)?.localizedDescription, "Failed to request WeChat service.")
    }

    func testHandleNextActionInvalidPayloadFailure() async {
        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "type": "call_sdk",
            "data": ["timeStamp": "not-a-number"]
        ]) as! AWXConfirmPaymentNextAction

        let result = await provider.handleNextAction(nextAction)

        XCTAssertTrue(result.isFailure)
        XCTAssertNotNil(result.error)
    }

    func testHandleNextActionMissingPayloadFailure() async {
        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "type": "call_sdk"
        ]) as! AWXConfirmPaymentNextAction

        let result = await provider.handleNextAction(nextAction)

        XCTAssertTrue(result.isFailure)
        XCTAssertNotNil(result.error)
    }
}

private extension PaymentResult {
    var isSuccess: Bool {
        if case .success = self { return true }
        return false
    }

    var isInProgress: Bool {
        if case .inProgress = self { return true }
        return false
    }

    var isFailure: Bool {
        if case .failure = self { return true }
        return false
    }
}

private func nextAction(prepayId: String = "wx_prepay") -> AWXConfirmPaymentNextAction {
    AWXConfirmPaymentNextAction.decode(fromJSON: [
        "type": "call_sdk",
        "data": [
            "appId": "wx123",
            "timeStamp": "1710000000",
            "nonceStr": "nonce",
            "prepayId": prepayId,
            "partnerId": "190000",
            "package": "Sign=WXPay",
            "sign": "ABCD"
        ]
    ]) as! AWXConfirmPaymentNextAction
}
