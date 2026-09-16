//
//  RedirectActionProviderTests.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 14/9/26.
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
#if canImport(AirwallexCoreSwift)
import AirwallexCoreSwift
#endif
@testable import AirwallexPayment
import UIKit
import XCTest

@MainActor
class RedirectActionProviderTests: XCTestCase {

    private var session: Session!
    private var provider: RedirectActionProvider!
    private var didDismiss = false

    override func setUp() {
        super.setUp()
        session = TestSessionFactory.session(returnURL: "https://example.com")
        didDismiss = false
        provider = RedirectActionProvider(
            context: ActionContext(
                session: session,
                hostViewController: nil,
                dismissPresented: { [weak self] in
                    self?.didDismiss = true
                }
            )
        )
    }

    override func tearDown() {
        provider = nil
        session = nil
        super.tearDown()
    }

    func testFactoryResolvesProvider() {
        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "type": "redirect",
            "url": "https://example.com"
        ]) as! AWXConfirmPaymentNextAction
        let resolved = ActionProviderFactory.make(
            for: nextAction,
            context: ActionContext(session: session, hostViewController: nil, dismissPresented: {})
        )
        XCTAssertTrue(resolved is RedirectActionProvider)
    }

    func testFactoryCallSDKWithoutWeChatReturnsUnknown() {
        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "type": "call_sdk"
        ]) as! AWXConfirmPaymentNextAction
        let resolved = ActionProviderFactory.make(
            for: nextAction,
            context: ActionContext(session: session, hostViewController: nil, dismissPresented: {})
        )
        XCTAssertTrue(resolved is UnknownActionProvider)
    }

    func testHandleOpensURLAndCompletesInProgress() async {
        var opened: [URL] = []
        provider.openURL = { url in
            opened.append(url)
            return true
        }

        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "url": "http://abc.net"
        ]) as! AWXConfirmPaymentNextAction
        let result = await provider.handleNextAction(nextAction)

        XCTAssertTrue(didDismiss)
        XCTAssertEqual(opened.map(\.absoluteString), ["http://abc.net"])
        XCTAssertEqual(result.status, .inProgress)
        XCTAssertNil(result.error)
    }

    func testHandleFallsBackWhenPrimaryOpenFails() async {
        var opened: [URL] = []
        provider.openURL = { url in
            opened.append(url)
            return url.absoluteString.contains("example")
        }

        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "url": "http://abc.net",
            "fallback_url": "http://example.com"
        ]) as! AWXConfirmPaymentNextAction
        let result = await provider.handleNextAction(nextAction)

        XCTAssertEqual(opened.map(\.absoluteString), ["http://abc.net", "http://example.com"])
        XCTAssertEqual(result.status, .inProgress)
    }

    func testHandleFailsWhenPrimaryAndFallbackOpenFail() async {
        provider.openURL = { _ in false }

        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "url": "http://abc.net",
            "fallback_url": "http://example.com"
        ]) as! AWXConfirmPaymentNextAction
        let result = await provider.handleNextAction(nextAction)

        XCTAssertEqual(result.status, .failure)
        XCTAssertEqual((result.error as NSError?)?.localizedDescription, "Redirect to app failed.")
        XCTAssertEqual((result.error as NSError?)?.userInfo[NSURLErrorKey] as? String, "http://example.com")
    }

    func testHandleFailsWhenPrimaryOpenFailsWithoutFallback() async {
        provider.openURL = { _ in false }

        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "url": "http://abc.net"
        ]) as! AWXConfirmPaymentNextAction
        let result = await provider.handleNextAction(nextAction)

        XCTAssertEqual(result.status, .failure)
        XCTAssertEqual((result.error as NSError?)?.userInfo[NSURLErrorKey] as? String, "http://abc.net")
    }
}
