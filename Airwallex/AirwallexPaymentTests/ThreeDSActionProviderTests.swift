//
//  ThreeDSActionProviderTests.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 8/9/26.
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
class ThreeDSActionProviderTests: XCTestCase {

    private var host: MockProviderDelegate!
    private var session: Session!
    private var provider: ThreeDSActionProvider!

    override func setUp() {
        super.setUp()
        host = MockProviderDelegate()
        let intent = AWXPaymentIntent()
        intent.id = "int_123"
        intent.amount = NSDecimalNumber(string: "10.00")
        intent.currency = "USD"
        session = Session(
            paymentIntent: intent,
            countryCode: "US",
            returnURL: "https://www.airwallex.com"
        )
        provider = ThreeDSActionProvider(
            context: ActionContext(
                session: session,
                hostViewController: host,
                dismissPresented: {}
            )
        )
        AWXTheme.shared().tintColor = UIColor(red: 0, green: 0, blue: 0, alpha: 1)
    }

    override func tearDown() {
        AWXTheme.shared().tintColor = nil
        provider = nil
        host = nil
        session = nil
        super.tearDown()
    }

    // MARK: - handleNextAction

    func testHandleNextAction_withURL_presentsWebView() async {
        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "type": "redirect_iframe",
            "method": "GET",
            "url": "https://pci-api.airwallex.com/api/v1/pa/gateway/nl/domain_secure/redirect/start?key=abc"
        ]) as! AWXConfirmPaymentNextAction

        let task = Task {
            await provider.handleNextAction(nextAction)
        }
        await Task.yield()
        await Task.yield()

        let nav = host.presentedViewControllerSpy as? UINavigationController
        let webView = nav?.viewControllers.first as? ThreeDSViewController
        XCTAssertNotNil(webView)

        let components = URLComponents(url: webView!.url, resolvingAgainstBaseURL: false)
        XCTAssertEqual(components?.queryItems?.first(where: { $0.name == "color" })?.value, "#000000")
        XCTAssertEqual(components?.queryItems?.first(where: { $0.name == "key" })?.value, "abc")
        task.cancel()
    }

    func testHandleNextAction_withMissingURL_completesWithError() async {
        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "type": "redirect_iframe"
        ]) as! AWXConfirmPaymentNextAction

        let result = await provider.handleNextAction(nextAction)

        XCTAssertEqual(result.status, .failure)
        XCTAssertEqual((result.error as NSError?)?.domain, AWXSDKErrorDomain)
        XCTAssertEqual((result.error as NSError?)?.localizedDescription, "Missing 3DS redirect URL.")
    }

    func testFactoryResolvesProvider() {
        let nextAction = AWXConfirmPaymentNextAction.decode(fromJSON: [
            "type": "redirect_iframe",
            "url": "https://example.com"
        ]) as! AWXConfirmPaymentNextAction
        let resolved = ActionProviderFactory.make(
            for: nextAction,
            context: ActionContext(session: session, hostViewController: host, dismissPresented: {})
        )
        XCTAssertTrue(resolved is ThreeDSActionProvider)
    }

    // MARK: - handleReturnURL

    func testHandleReturnURL_withCancelError_completesWithCancel() async {
        let cancelError = NSError(
            domain: AWXSDKErrorDomain,
            code: AWXSDKErrorCode.userCancelled.rawValue,
            userInfo: [NSLocalizedDescriptionKey: "3DS has been cancelled by user."]
        )

        let result = await provider.handleReturnURL(nil, error: cancelError)

        XCTAssertEqual(result.status, .cancel)
        XCTAssertNil(result.error)
    }

    func testHandleReturnURL_withOtherError_completesWithFailure() async {
        let otherError = NSError(
            domain: AWXSDKErrorDomain,
            code: -1,
            userInfo: [NSLocalizedDescriptionKey: "Unknown issue."]
        )

        let result = await provider.handleReturnURL(nil, error: otherError)

        XCTAssertEqual(result.status, .failure)
        XCTAssertEqual((result.error as NSError?)?.localizedDescription, "Unknown issue.")
    }

    func testHandleReturnURL_withErrorCodeInQuery_completesWithFailure() async {
        let result = await provider.handleReturnURL(
            "https://www.airwallex.com/?error_code=three_ds_failed&error_message=Authentication%20failed",
            error: nil
        )

        XCTAssertEqual(result.status, .failure)
        XCTAssertEqual((result.error as NSError?)?.localizedDescription, "Authentication failed")
    }

    func testHandleReturnURL_withSuccessURL_oneOffCompletesWithoutRetrievingIntent() async {
        var retrieveIntentCount = 0
        provider.retrieveIntentOverride = {
            retrieveIntentCount += 1
            return .success(paymentConsentId: nil)
        }

        let result = await provider.handleReturnURL("https://www.airwallex.com/?payment_intent_id=int_123", error: nil)

        XCTAssertEqual(retrieveIntentCount, 0)
        XCTAssertEqual(result.status, .success)
        XCTAssertNil(result.paymentConsentId)
    }

    func testHandleReturnURL_withSuccessURL_recurringRetrievesIntent() async {
        provider = ThreeDSActionProvider(
            context: ActionContext(
                session: TestSessionFactory.recurringSession(),
                hostViewController: host,
                dismissPresented: {}
            )
        )
        var retrieveIntentCount = 0
        provider.retrieveIntentOverride = {
            retrieveIntentCount += 1
            return .success(paymentConsentId: "cst_123")
        }

        let result = await provider.handleReturnURL("https://www.airwallex.com/?payment_intent_id=int_123", error: nil)

        XCTAssertEqual(retrieveIntentCount, 1)
        XCTAssertEqual(result.status, .success)
        XCTAssertEqual(result.paymentConsentId, "cst_123")
    }
}
