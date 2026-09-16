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

    override func setUp() {
        super.setUp()
        let session = FakeSession()
        session.returnURL = "https://example.com/return"
        provider = WeChatPayActionProvider(
            context: ActionContext(
                session: session,
                hostViewController: nil,
                dismissPresented: {}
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
        XCTAssertEqual(result.status, .success)
        XCTAssertNil(result.paymentConsentId)
        XCTAssertNil(result.error)
    }

    func testHandleNextActionMockURLFailure() async {
        provider.fetchMockURL = { _ in
            throw URLError(.notConnectedToInternet)
        }

        let result = await provider.handleNextAction(
            nextAction(prepayId: "https://pci-api.airwallex.com/mock/wechat")
        )

        XCTAssertEqual(result.status, .failure)
        XCTAssertEqual((result.error as? URLError)?.code, .notConnectedToInternet)
    }

    func testHandleNextActionSendPayRequestInProgress() async {
        var sent: [PayReq] = []
        provider.sendPayRequest = { request in
            sent.append(request)
            return true
        }

        let result = await provider.handleNextAction(nextAction())

        XCTAssertEqual(result.status, .inProgress)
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

        XCTAssertEqual(result.status, .failure)
        XCTAssertEqual((result.error as NSError?)?.domain, AWXSDKErrorDomain)
        XCTAssertEqual((result.error as NSError?)?.localizedDescription, "Failed to request WeChat service.")
    }

    func testHandleNextActionInvalidPayloadFailure() async {
        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "type": "call_sdk",
            "data": ["timeStamp": "not-a-number"]
        ]) as! AWXConfirmPaymentNextAction

        let result = await provider.handleNextAction(nextAction)

        XCTAssertEqual(result.status, .failure)
        XCTAssertNotNil(result.error)
    }

    func testHandleNextActionMissingPayloadFailure() async {
        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "type": "call_sdk"
        ]) as! AWXConfirmPaymentNextAction

        let result = await provider.handleNextAction(nextAction)

        XCTAssertEqual(result.status, .failure)
        XCTAssertNotNil(result.error)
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

private final class FakeSession: NSObject, AWXSession {
    var countryCode = "AU"
    var lang: String?
    var billing: AWXPlaceDetails?
    var requiredBillingContactFields: RequiredBillingContactFields = .name
    var applePayOptions: AWXApplePayOptions?
    var paymentMethods: [String]?
    var returnURL: String?
    var hidePaymentConsents = false
    var paymentIntent: AWXPaymentIntent?
    var autoCapture = true
    var nextTriggerByType: AirwallexNextTriggerByType = .customerType
    var merchantTriggerReason: AirwallexMerchantTriggerReason = .undefined
    var transactionMode: String { AWXPaymentTransactionModeOneOff }
    var customerId: String? { nil }
    var currency: String { "AUD" }
    var amount: NSDecimalNumber { 1 }
    var paymentIntentId: String? { "int_test" }
    func updateInitialPaymentIntentId(_ initialPaymentIntentId: String) {}
}
