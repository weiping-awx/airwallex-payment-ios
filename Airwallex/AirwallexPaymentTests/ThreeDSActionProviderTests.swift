//
//  ThreeDSActionProviderTests.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 8/9/26.
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
import UIKit
import XCTest

class ThreeDSActionProviderTests: XCTestCase {

    private var mockDelegate: MockProviderDelegate!
    private var session: Session!
    private var provider: ThreeDSActionProvider!

    override func setUp() {
        super.setUp()
        mockDelegate = MockProviderDelegate()
        let intent = AWXPaymentIntent()
        intent.id = "int_123"
        intent.amount = NSDecimalNumber(string: "10.00")
        intent.currency = "USD"
        session = Session(
            paymentIntent: intent,
            countryCode: "US",
            returnURL: "https://www.airwallex.com"
        )
        provider = ThreeDSActionProvider(delegate: mockDelegate, session: session)
        AWXTheme.shared().tintColor = UIColor(red: 0, green: 0, blue: 0, alpha: 1)
    }

    override func tearDown() {
        AWXTheme.shared().tintColor = nil
        provider = nil
        mockDelegate = nil
        session = nil
        super.tearDown()
    }

    // MARK: - handleNextAction

    func testHandleNextAction_withURL_presentsWebView() {
        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "type": "redirect_iframe",
            "method": "GET",
            "url": "https://pci-api.airwallex.com/api/v1/pa/gateway/nl/domain_secure/redirect/start?key=abc"
        ]) as! AWXConfirmPaymentNextAction

        provider.handle(nextAction)

        XCTAssertEqual(mockDelegate.didStartRequest, 1)
        let nav = mockDelegate.presentedViewControllerSpy as? UINavigationController
        let webView = nav?.viewControllers.first as? ThreeDSViewController
        XCTAssertNotNil(webView)

        let components = URLComponents(url: webView!.url, resolvingAgainstBaseURL: false)
        XCTAssertEqual(components?.queryItems?.first(where: { $0.name == "color" })?.value, "#000000")
        XCTAssertEqual(components?.queryItems?.first(where: { $0.name == "key" })?.value, "abc")
    }

    func testHandleNextAction_withMissingURL_completesWithError() {
        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "type": "redirect_iframe"
        ]) as! AWXConfirmPaymentNextAction

        provider.handle(nextAction)

        XCTAssertEqual(mockDelegate.completionStatus, .failure)
        XCTAssertEqual((mockDelegate.completionError as NSError?)?.domain, AWXSDKErrorDomain)
        XCTAssertEqual((mockDelegate.completionError as NSError?)?.localizedDescription, "Missing 3DS redirect URL.")
    }

    func testClassToHandleNextActionResolvesProvider() {
        _ = ThreeDSActionProvider.self
        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "type": "redirect_iframe",
            "url": "https://example.com"
        ]) as! AWXConfirmPaymentNextAction
        XCTAssertTrue(ClassToHandleNextActionForType(nextAction) is ThreeDSActionProvider.Type)
        XCTAssertTrue(NSClassFromString("AWX3DSActionProvider") is ThreeDSActionProvider.Type)
    }

    // MARK: - handleReturnURL

    func testHandleReturnURL_withCancelError_completesWithCancel() {
        let cancelError = NSError(
            domain: AWXSDKErrorDomain,
            code: AWXSDKErrorCode.userCancelled.rawValue,
            userInfo: [NSLocalizedDescriptionKey: "3DS has been cancelled by user."]
        )

        provider.handleReturnURL(nil, error: cancelError)

        XCTAssertEqual(mockDelegate.completionStatus, .cancel)
        XCTAssertNil(mockDelegate.completionError)
    }

    func testHandleReturnURL_withOtherError_completesWithFailure() {
        let otherError = NSError(
            domain: AWXSDKErrorDomain,
            code: -1,
            userInfo: [NSLocalizedDescriptionKey: "Unknown issue."]
        )

        provider.handleReturnURL(nil, error: otherError)

        XCTAssertEqual(mockDelegate.completionStatus, .failure)
        XCTAssertEqual((mockDelegate.completionError as NSError?)?.localizedDescription, "Unknown issue.")
    }

    func testHandleReturnURL_withErrorCodeInQuery_completesWithFailure() {
        provider.handleReturnURL(
            "https://www.airwallex.com/?error_code=three_ds_failed&error_message=Authentication%20failed",
            error: nil
        )

        XCTAssertEqual(mockDelegate.completionStatus, .failure)
        XCTAssertEqual((mockDelegate.completionError as NSError?)?.localizedDescription, "Authentication failed")
    }

    func testHandleReturnURL_withSuccessURL_retrievesIntent() {
        let spy = RetrievingSpy(delegate: mockDelegate, session: session)

        spy.handleReturnURL("https://www.airwallex.com/?payment_intent_id=int_123", error: nil)

        XCTAssertEqual(spy.retrieveIntentCount, 1)
    }
}

private class RetrievingSpy: ThreeDSActionProvider {
    var retrieveIntentCount = 0

    override func retrieveIntent() {
        retrieveIntentCount += 1
    }
}
