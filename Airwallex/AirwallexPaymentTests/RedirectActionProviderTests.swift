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

class RedirectActionProviderTests: XCTestCase {

    private var mockDelegate: MockProviderDelegate!
    private var session: Session!
    private var provider: RedirectActionProvider!

    override func setUp() {
        super.setUp()
        mockDelegate = MockProviderDelegate()
        session = TestSessionFactory.session(returnURL: "https://example.com")
        provider = RedirectActionProvider(delegate: mockDelegate, session: session)
    }

    override func tearDown() {
        provider = nil
        mockDelegate = nil
        session = nil
        super.tearDown()
    }

    func testClassToHandleNextActionResolvesProvider() {
        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "type": "redirect",
            "url": "https://example.com"
        ]) as! AWXConfirmPaymentNextAction
        XCTAssertTrue(ClassToHandleNextActionForType(nextAction) is RedirectActionProvider.Type)
        XCTAssertTrue(NSClassFromString("AWXRedirectActionProvider") is RedirectActionProvider.Type)
    }

    func testHandleOpensURLAndCompletesInProgress() {
        var opened: [URL] = []
        provider.openURL = { url, completion in
            opened.append(url)
            completion(true)
        }

        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "url": "http://abc.net"
        ]) as! AWXConfirmPaymentNextAction
        provider.handle(nextAction)

        XCTAssertEqual(opened.map(\.absoluteString), ["http://abc.net"])
        XCTAssertEqual(mockDelegate.completionStatus, .inProgress)
        XCTAssertNil(mockDelegate.completionError)
    }

    func testHandleFallsBackWhenPrimaryOpenFails() {
        var opened: [URL] = []
        provider.openURL = { url, completion in
            opened.append(url)
            completion(url.absoluteString.contains("example"))
        }

        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "url": "http://abc.net",
            "fallback_url": "http://example.com"
        ]) as! AWXConfirmPaymentNextAction
        provider.handle(nextAction)

        XCTAssertEqual(opened.map(\.absoluteString), ["http://abc.net", "http://example.com"])
        XCTAssertEqual(mockDelegate.completionStatus, .inProgress)
    }

    func testHandleFailsWhenPrimaryAndFallbackOpenFail() {
        provider.openURL = { _, completion in
            completion(false)
        }

        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "url": "http://abc.net",
            "fallback_url": "http://example.com"
        ]) as! AWXConfirmPaymentNextAction
        provider.handle(nextAction)

        XCTAssertEqual(mockDelegate.completionStatus, .failure)
        XCTAssertEqual((mockDelegate.completionError as NSError?)?.localizedDescription, "Redirect to app failed.")
        XCTAssertEqual((mockDelegate.completionError as NSError?)?.userInfo[NSURLErrorKey] as? String, "http://example.com")
    }

    func testHandleFailsWhenPrimaryOpenFailsWithoutFallback() {
        provider.openURL = { _, completion in
            completion(false)
        }

        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "url": "http://abc.net"
        ]) as! AWXConfirmPaymentNextAction
        provider.handle(nextAction)

        XCTAssertEqual(mockDelegate.completionStatus, .failure)
        XCTAssertEqual((mockDelegate.completionError as NSError?)?.userInfo[NSURLErrorKey] as? String, "http://abc.net")
    }
}
