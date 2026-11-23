//
//  RedirectActionProviderTests.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 14/9/26.
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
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
            context: PaymentContext(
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
        let nextAction = NextAction(type: "redirect", url: "https://example.com")
        let resolved = ActionProviderFactory.make(
            for: nextAction,
            context: PaymentContext(session: session, hostViewController: nil)
        )
        XCTAssertTrue(resolved is RedirectActionProvider)
    }

    func testFactoryCallSDKWithoutWeChatReturnsUnknown() throws {
        let nextAction = NextAction(type: "call_sdk")
        let resolved = ActionProviderFactory.make(
            for: nextAction,
            context: PaymentContext(session: session, hostViewController: nil)
        )
        XCTAssertTrue(resolved is UnknownActionProvider)
    }

    func testHandleOpensURLAndCompletesInProgress() async {
        var opened: [URL] = []
        provider.openURL = { url in
            opened.append(url)
            return true
        }

        let nextAction = NextAction(type: "redirect", url: "http://abc.net")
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

        let nextAction = NextAction(type: "redirect", url: "http://abc.net", fallbackUrl: "http://example.com")
        let result = await provider.handleNextAction(nextAction)

        XCTAssertEqual(opened.map(\.absoluteString), ["http://abc.net", "http://example.com"])
        XCTAssertTrue(result.isInProgress)
    }

    func testHandleFailsWhenPrimaryAndFallbackOpenFail() async {
        provider.openURL = { _ in false }

        let nextAction = NextAction(type: "redirect", url: "http://abc.net", fallbackUrl: "http://example.com")
        let result = await provider.handleNextAction(nextAction)

        XCTAssertTrue(result.isFailure)
        XCTAssertEqual(result.error?.code, .redirectFailed)
        XCTAssertEqual(result.error?.message, "Redirect to app failed: http://example.com")
        XCTAssertEqual(result.error?.additionalInfo[.url], "http://example.com")
    }

    func testHandleFailsWhenPrimaryOpenFailsWithoutFallback() async {
        provider.openURL = { _ in false }

        let nextAction = NextAction(type: "redirect", url: "http://abc.net")
        let result = await provider.handleNextAction(nextAction)

        XCTAssertTrue(result.isFailure)
        XCTAssertEqual(result.error?.code, .redirectFailed)
        XCTAssertEqual(result.error?.message, "Redirect to app failed: http://abc.net")
        XCTAssertEqual(result.error?.additionalInfo[.url], "http://abc.net")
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
