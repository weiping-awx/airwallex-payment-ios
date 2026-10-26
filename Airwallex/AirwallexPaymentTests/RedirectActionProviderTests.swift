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
    private var hostViewController: MockHostViewController!

    override func setUpWithError() throws {
        try super.setUpWithError()
        session = TestSessionFactory.session(returnURL: "https://example.com")
        hostViewController = MockHostViewController()
        provider = RedirectActionProvider(
            context: try PaymentContext(
                session: session,
                hostViewController: hostViewController
            )
        )
    }

    override func tearDown() {
        provider = nil
        hostViewController = nil
        session = nil
        super.tearDown()
    }

    func testFactoryResolvesProvider() throws {
        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "type": "redirect",
            "url": "https://example.com"
        ]) as! AWXConfirmPaymentNextAction
        let resolved = ActionProviderFactory.make(
            for: nextAction,
            context: try PaymentContext(session: session, hostViewController: nil)
        )
        XCTAssertTrue(resolved is RedirectActionProvider)
    }

    func testFactoryCallSDKWithoutWeChatReturnsUnknown() throws {
        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "type": "call_sdk"
        ]) as! AWXConfirmPaymentNextAction
        let resolved = ActionProviderFactory.make(
            for: nextAction,
            context: try PaymentContext(session: session, hostViewController: nil)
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

        XCTAssertTrue(hostViewController.spyPresented.dismissCalled)
        XCTAssertEqual(opened.map(\.absoluteString), ["http://abc.net"])
        XCTAssertTrue(result.isInProgress)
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
        XCTAssertTrue(result.isInProgress)
    }

    func testHandleFailsWhenPrimaryAndFallbackOpenFail() async {
        provider.openURL = { _ in false }

        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "url": "http://abc.net",
            "fallback_url": "http://example.com"
        ]) as! AWXConfirmPaymentNextAction
        let result = await provider.handleNextAction(nextAction)

        XCTAssertTrue(result.isFailure)
        XCTAssertEqual((result.error as NSError?)?.localizedDescription, "Redirect to app failed.")
        XCTAssertEqual((result.error as NSError?)?.userInfo[NSURLErrorKey] as? String, "http://example.com")
    }

    func testHandleFailsWhenPrimaryOpenFailsWithoutFallback() async {
        provider.openURL = { _ in false }

        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "url": "http://abc.net"
        ]) as! AWXConfirmPaymentNextAction
        let result = await provider.handleNextAction(nextAction)

        XCTAssertTrue(result.isFailure)
        XCTAssertEqual((result.error as NSError?)?.userInfo[NSURLErrorKey] as? String, "http://abc.net")
    }
}

@MainActor
private class MockHostViewController: UIViewController {
    let spyPresented = SpyPresentedViewController()
    override var presentedViewController: UIViewController? {
        spyPresented
    }
}

@MainActor
private class SpyPresentedViewController: UIViewController {
    var dismissCalled = false
    override func dismiss(animated flag: Bool, completion: (() -> Void)? = nil) {
        dismissCalled = true
        completion?()
    }
}
