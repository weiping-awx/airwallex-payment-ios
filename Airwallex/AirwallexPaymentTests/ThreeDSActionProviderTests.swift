//
//  ThreeDSActionProviderTests.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 8/9/26.
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCore
@testable import AirwallexPayment
import UIKit
import WebKit
import XCTest

@MainActor
class ThreeDSActionProviderTests: XCTestCase {

    private var host: MockProviderDelegate!
    private var session: Session!
    private var provider: ThreeDSActionProvider!

    override func setUpWithError() throws {
        try super.setUpWithError()
        host = MockProviderDelegate()
        let intent = PaymentIntent(
            id: "int_123",
            status: .requiresPaymentMethod,
            amount: Decimal(string: "10.00"),
            currency: "USD",
            clientSecret: "client_secret"
        )
        session = Session(
            paymentIntent: intent,
            countryCode: "US",
            returnURL: "https://www.airwallex.com"
        )
        provider = ThreeDSActionProvider(
            context: PaymentContext(
                session: session,
                hostViewController: host
            )
        )
        Palette.tintColor = UIColor(red: 0, green: 0, blue: 0, alpha: 1)
    }

    override func tearDown() {
        Palette.tintColor = nil
        provider = nil
        host = nil
        session = nil
        super.tearDown()
    }

    // MARK: - handleNextAction

    func testHandleNextAction_withURL_presentsWebView() async {
        let nextAction = NextAction(
            type: "redirect_iframe",
            url: "https://pci-api.airwallex.com/api/v1/pa/gateway/nl/domain_secure/redirect/start?key=abc",
            method: "GET"
        )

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
        let nextAction = NextAction(type: "redirect_iframe")

        let result = await provider.handleNextAction(nextAction)

        XCTAssertTrue(result.isFailure)
        XCTAssertEqual((result.error as NSError?)?.domain, AirwallexError.errorDomain)
        XCTAssertEqual((result.error as NSError?)?.localizedDescription, "Missing 3DS redirect URL.")
    }

    func testFactoryResolvesProvider() throws {
        let nextAction = NextAction(type: "redirect_iframe", url: "https://example.com")
        let resolved = ActionProviderFactory.make(
            for: nextAction,
            context: PaymentContext(session: session, hostViewController: host)
        )
        XCTAssertTrue(resolved is ThreeDSActionProvider)
    }

    // MARK: - handleNextAction & handleReturnURL

    func testHandleNextAction_whenWebViewCancelled_completesWithCancel() async throws {
        let nextAction = NextAction(
            type: "redirect_iframe",
            url: "https://pci-api.airwallex.com/api/v1/pa/gateway/nl/domain_secure/redirect/start?key=abc",
            method: "GET"
        )

        let task = Task {
            await provider.handleNextAction(nextAction)
        }
        await Task.yield()
        await Task.yield()

        let nav = try XCTUnwrap(host.presentedViewControllerSpy as? UINavigationController)
        let webVC = try XCTUnwrap(nav.viewControllers.first as? ThreeDSViewController)
        _ = webVC.view
        let closeItem = try XCTUnwrap(webVC.navigationItem.leftBarButtonItem)
        _ = closeItem.target?.perform(closeItem.action)

        let result = await task.value
        XCTAssertTrue(result.isCancel)
        XCTAssertNil(result.error)
    }

    func testHandleNextAction_whenWebViewNavigationFails_completesWithFailure() async throws {
        let nextAction = NextAction(
            type: "redirect_iframe",
            url: "https://pci-api.airwallex.com/api/v1/pa/gateway/nl/domain_secure/redirect/start?key=abc",
            method: "GET"
        )

        let task = Task {
            await provider.handleNextAction(nextAction)
        }
        await Task.yield()
        await Task.yield()

        let nav = try XCTUnwrap(host.presentedViewControllerSpy as? UINavigationController)
        let webVC = try XCTUnwrap(nav.viewControllers.first as? ThreeDSViewController)
        _ = webVC.view
        webVC.webView(
            WKWebView(),
            didFail: nil,
            withError: NSError(domain: NSURLErrorDomain, code: NSURLErrorTimedOut, userInfo: [NSLocalizedDescriptionKey: "Unknown issue."])
        )

        let result = await task.value
        XCTAssertTrue(result.isFailure)
        XCTAssertEqual(result.error?.code, .threeDSFailed)
        XCTAssertEqual(result.error?.localizedDescription, "Unknown issue.")
    }

    func testHandleReturnURL_withErrorCodeInQuery_completesWithFailure() async {
        let result = await provider.handleReturnURL(
            "https://www.airwallex.com/?error_code=three_ds_failed&error_message=Authentication%20failed"
        )

        XCTAssertTrue(result.isFailure)
        XCTAssertEqual(result.error?.localizedDescription, "Authentication failed")
    }

    func testHandleReturnURL_withSuccessURL_oneOffRetrievesConsent() async {
        var retrieveIntentCount = 0
        provider.retrieveIntentOverride = {
            retrieveIntentCount += 1
            return .success(consentId: "cst_oneoff")
        }

        let result = await provider.handleReturnURL("https://www.airwallex.com/?payment_intent_id=int_123")

        XCTAssertEqual(retrieveIntentCount, 1)
        XCTAssertTrue(result.isSuccess)
        XCTAssertEqual(result.consentId, "cst_oneoff")
    }

    func testHandleReturnURL_checkoutSessionRetrievesConsentId() async throws {
        PaymentContext.resetConfigurationForTesting()
        try PaymentContext.configure(mode: .preview)
        let tracker = ThreeDSFakeTracker()
        let logger = AnalyticsLogger.shared
        logger.updateTracker(mode: .preview, tracker: tracker)
        logger.recordsWhileTesting = true
        defer {
            logger.recordsWhileTesting = false
            PaymentContext.resetConfigurationForTesting()
        }

        let apiClient = MockAPIClient()
        apiClient.checkoutSessionRetrieve.handler = { _ in
            CheckoutSessionResponse(
                sellerId: "seller",
                mode: .payment,
                status: .completed,
                expiresAt: "2026-10-26T00:00:00Z",
                configuration: .init(),
                dataCollection: .init(),
                paymentIntent: PaymentIntent(
                    id: "int_checkout",
                    status: .succeeded,
                    latestPaymentAttempt: PaymentAttempt(
                        id: "att_1",
                        status: .authorized,
                        paymentConsentId: "cst_checkout"
                    )
                )
            )
        }
        let context = PaymentContext(
            session: Session(checkoutToken: "checkout-token"),
            hostViewController: host,
            apiClient: apiClient
        )
        provider = ThreeDSActionProvider(context: context)

        let result = await provider.handleReturnURL("https://www.airwallex.com/?payment_intent_id=int_checkout")

        XCTAssertEqual(apiClient.checkoutSessionRetrieve.requests.count, 1)
        XCTAssertTrue(apiClient.retrievePaymentIntent.requests.isEmpty)
        XCTAssertTrue(result.isSuccess)
        XCTAssertEqual(result.consentId, "cst_checkout")

        context.analytics.log(action: .paymentSuccess)
        XCTAssertEqual(tracker.infoEvents.count, 1)
        XCTAssertEqual(tracker.infoEvents[0].info["paymentIntentId"] as? String, "int_checkout")
    }

    func testHandleReturnURL_paymentIntentRetrievesConsentId() async {
        let apiClient = MockAPIClient()
        apiClient.retrievePaymentIntent.handler = { request in
            XCTAssertEqual(request.intentId, "int_123")
            return PaymentIntent(
                id: "int_123",
                status: .succeeded,
                paymentConsentId: "cst_intent"
            )
        }
        provider = ThreeDSActionProvider(
            context: PaymentContext(
                session: session,
                hostViewController: host,
                apiClient: apiClient
            )
        )

        let result = await provider.handleReturnURL("https://www.airwallex.com/?payment_intent_id=int_123")

        XCTAssertEqual(apiClient.retrievePaymentIntent.requests.count, 1)
        XCTAssertTrue(apiClient.checkoutSessionRetrieve.requests.isEmpty)
        XCTAssertTrue(result.isSuccess)
        XCTAssertEqual(result.consentId, "cst_intent")
    }

    func testHandleReturnURL_missingConsentIdSucceedsWithNil() async {
        let apiClient = MockAPIClient()
        apiClient.retrievePaymentIntent.handler = { _ in
            PaymentIntent(id: "int_123", status: .succeeded)
        }
        provider = ThreeDSActionProvider(
            context: PaymentContext(
                session: session,
                hostViewController: host,
                apiClient: apiClient
            )
        )

        let result = await provider.handleReturnURL("https://www.airwallex.com/?payment_intent_id=int_123")

        XCTAssertTrue(result.isSuccess)
        XCTAssertNil(result.consentId)
    }

    func testHandleReturnURL_withSuccessURL_recurringRetrievesIntent() async throws {
        provider = ThreeDSActionProvider(
            context: PaymentContext(
                session: TestSessionFactory.recurringSession(),
                hostViewController: host
            )
        )
        var retrieveIntentCount = 0
        provider.retrieveIntentOverride = {
            retrieveIntentCount += 1
            return .success(consentId: "cst_123")
        }

        let result = await provider.handleReturnURL("https://www.airwallex.com/?payment_intent_id=int_123")

        XCTAssertEqual(retrieveIntentCount, 1)
        XCTAssertTrue(result.isSuccess)
        XCTAssertEqual(result.consentId, "cst_123")
    }
}

private final class ThreeDSFakeTracker: AnalyticsTracking {
    var extraCommonData: [String: Any] = [:]
    var infoEvents: [(name: String, info: [String: Any])] = []
    var errorEvents: [(name: String, info: [String: Any])] = []

    func info(eventName: String, extraInfo: [String: Any]) {
        infoEvents.append((eventName, extraInfo))
    }

    func error(eventName: String, extraInfo: [String: Any]) {
        errorEvents.append((eventName, extraInfo))
    }
}
