import AirwallexCore
@testable import AirwallexPayment
import Foundation
import PassKit
import UIKit
import XCTest

@MainActor
class ApplePayProviderTests: XCTestCase {

    private var mockPaymentIntent: PaymentIntent!
    private var mockSession: Session!
    private var mockFactory: MockPaymentAuthorizationControllerFactory!
    private var apiClient: MockAPIClient!

    override func setUp() {
        super.setUp()
        apiClient = MockAPIClient()
        mockFactory = MockPaymentAuthorizationControllerFactory()

        let paymentIntent = PaymentIntent(
            id: "test_intent_id",
            status: .requiresPaymentMethod,
            amount: Decimal(string: "10.00"),
            currency: "USD",
            clientSecret: "mock_client_secret"
        )
        mockPaymentIntent = paymentIntent

        let applePayOptions = ApplePayOptions(merchantIdentifier: "merchant.com.test")
        mockSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            applePayOptions: applePayOptions,
            returnURL: "https://example.com"
        )
    }

    override func tearDown() {
        apiClient = nil
        super.tearDown()
    }

    func testInitialization() {
        let provider = makeProvider()

        XCTAssertTrue(provider.session === mockSession)
        XCTAssertTrue(provider.apiClient === provider.context.apiClient)
    }

    func testCanHandleWithValidSession() {
        let methodType = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.applePay,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        XCTAssertTrue(ApplePayProvider.canHandle(mockSession, paymentMethod: methodType))
    }

    func testCanHandleWithInvalidSession() {
        let methodType = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.applePay,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let sessionWithoutApplePay = Session(paymentIntent: mockPaymentIntent, countryCode: "US")
        XCTAssertFalse(ApplePayProvider.canHandle(sessionWithoutApplePay, paymentMethod: methodType))
    }

    func testStartPaymentWithMissingApplePayOptions() async {
        mockSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            returnURL: "https://example.com"
        )

        let provider = makeProvider()
        let result = await provider.startPayment()

        XCTAssertTrue(result.isFailure)
        XCTAssertEqual(result.error?.code, .invalidApplePayConfiguration)
    }

    func testStartPaymentPresentation() async throws {
        try await withSheet { sheet in
            XCTAssertNotNil(self.mockFactory.lastRequest)
            XCTAssertTrue(sheet.controller.presentCalled)
            let result = await sheet.finish()
            XCTAssertTrue(result.isCancel)
        }
    }

    func testStartPaymentPresentationFailure() async {
        mockFactory.shouldSucceedPresentation = false

        let provider = makeProvider()
        let result = await provider.startPayment()

        XCTAssertNotNil(mockFactory.lastRequest)
        XCTAssertEqual(mockFactory.lastController?.presentCalled, true)
        XCTAssertTrue(result.isFailure)
        XCTAssertEqual(result.error?.code, .applePayPresentationFailed)
        XCTAssertEqual(result.error?.localizedDescription, "Failed to present Apple Pay Controller.")
        XCTAssertNotNil(result.error?.additionalInfo[.providerId])
        XCTAssertNotNil(result.error?.additionalInfo[.duration])
        XCTAssertEqual(result.error?.additionalInfo[.status], "notPresented")
        XCTAssertNotNil(result.error?.additionalInfo[.supportedNetworks])
        XCTAssertEqual(stateName(provider.paymentState), "notPresented")
    }

    func testDidAuthorizePaymentSuccess() async throws {
        apiClient.confirmPaymentIntent.handler = { _ in PaymentIntent(id: "int_test", status: .succeeded) }

        try await withSheet { sheet in
            let authorization = await sheet.provider.handleControllerDidAuthorize(payment: MockPKPayment())
            XCTAssertEqual(authorization.status, .success)
            let result = await sheet.finish()
            XCTAssertTrue(result.isSuccess)
            XCTAssertEqual(self.stateName(sheet.provider.paymentState), "complete")
        }
    }

    func testDidAuthorizeCheckoutSessionPaymentSuccess() async throws {
        let applePayOptions = ApplePayOptions(merchantIdentifier: "merchant.com.test")
        let checkoutSession = Session(checkoutToken: "checkout-token", applePayOptions: applePayOptions)
        checkoutSession.apply(makeCheckoutResponse(paymentConsentId: "cst_applepay"))
        mockSession = checkoutSession

        let confirmResponse = makeConfirmResponse(
            paymentConsentId: "cst_applepay",
            paymentIntent: .init(id: "int_checkout_123", status: .succeeded)
        )
        apiClient.confirmCheckoutSession.handler = { _ in confirmResponse }

        try await withSheet { sheet in
            let authorization = await sheet.provider.handleControllerDidAuthorize(payment: MockPKPayment())
            XCTAssertEqual(authorization.status, .success)
            let result = await sheet.finish()
            XCTAssertTrue(result.isSuccess)
            XCTAssertEqual(result.consentId, "cst_applepay")
            XCTAssertEqual(checkoutSession.paymentIntentId, "int_checkout_123")
            XCTAssertEqual(self.apiClient.confirmCheckoutSession.requests.count, 1)
            XCTAssertTrue(self.apiClient.confirmPaymentIntent.requests.isEmpty)
        }
    }

    func testDidAuthorizeCheckoutSessionPaymentWithNextAction() async throws {
        let applePayOptions = ApplePayOptions(merchantIdentifier: "merchant.com.test")
        let checkoutSession = Session(checkoutToken: "checkout-token", applePayOptions: applePayOptions)
        checkoutSession.apply(makeCheckoutResponse())
        mockSession = checkoutSession

        let confirmResponse = makeConfirmResponse(
            paymentIntent: .init(
                id: "int_checkout_3ds",
                status: .requiresCustomerAction,
                nextAction: NextAction(type: "redirect_iframe")
            )
        )
        apiClient.confirmCheckoutSession.handler = { _ in confirmResponse }

        try await withSheet { sheet in
            let authorization = await sheet.provider.handleControllerDidAuthorize(payment: MockPKPayment())
            XCTAssertEqual(authorization.status, .success)
            let result = await sheet.finish()
            XCTAssertTrue(result.isFailure)
            XCTAssertEqual(result.error?.localizedDescription, "Missing 3DS redirect URL.")
            XCTAssertEqual(checkoutSession.paymentIntentId, "int_checkout_3ds")
        }
    }

    func testDidAuthorizePaymentFailure() async throws {
        try await withSheet { sheet in
            let authorization = await sheet.provider.handleControllerDidAuthorize(payment: MockPKPayment())
            XCTAssertEqual(authorization.status, .failure)
            let result = await sheet.finish()
            XCTAssertTrue(result.isFailure)
            XCTAssertNotNil(result.error)
            XCTAssertEqual(self.stateName(sheet.provider.paymentState), "complete")
        }
    }

    func testCancelledPayment() async throws {
        try await withSheet { sheet in
            XCTAssertTrue(sheet.controller.presentCalled)
            let result = await sheet.finish()
            XCTAssertTrue(sheet.controller.dismissCalled)
            XCTAssertTrue(result.isCancel)
        }
    }

    func testPaymentSheetDismissedInPendingStatus() async throws {
        apiClient.confirmPaymentIntent.handler = { _ in
            try await Task.sleep(nanoseconds: 2_000_000_000)
            return PaymentIntent(id: "int_test", status: .succeeded)
        }

        try await withSheet { sheet in
            let confirmTask = Task { await sheet.provider.handleControllerDidAuthorize(payment: MockPKPayment()) }
            await self.waitUntilPending(sheet.provider)
            XCTAssertEqual(self.stateName(sheet.provider.paymentState), "pending")

            await sheet.provider.handleControllerDidFinish(sheet.controller)
            sheet.acknowledgeDismiss()
            XCTAssertTrue(sheet.controller.dismissCalled)

            let authorization = await confirmTask.value
            XCTAssertEqual(authorization.status, .success)
            let result = await sheet.finish()
            XCTAssertTrue(result.isSuccess)
            XCTAssertEqual(self.stateName(sheet.provider.paymentState), "complete")
        }
    }

    func testStartPaymentFailsWhenViewControllerInitializationFails() async {
        mockFactory.shouldCreateController = false
        let provider = makeProvider()
        let result = await provider.startPayment()

        XCTAssertTrue(result.isFailure)
        XCTAssertEqual(result.error?.localizedDescription, "Failed to initialize Apple Pay Controller.")
    }

    func testPresentationWindowPrefersHostViewControllerWindow() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 568))
        let host = UIViewController()
        window.rootViewController = host
        window.makeKeyAndVisible()

        let provider = makeProvider(hostViewController: host)
        let dummyController = PKPaymentAuthorizationController(paymentRequest: makeDummyPaymentRequest())
        XCTAssertEqual(provider.presentationWindow(for: dummyController), window)
    }

    func testPresentationWindowFallsBackToKeyWindow() {
        let provider = makeProvider()
        let dummyController = PKPaymentAuthorizationController(paymentRequest: makeDummyPaymentRequest())
        let window = provider.presentationWindow(for: dummyController)

        if let keyWindow = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .flatMap(\.windows)
            .first(where: { $0.isKeyWindow }) {
            XCTAssertEqual(window, keyWindow)
        } else {
            XCTAssertNil(window)
        }
    }

    private func makeProvider(
        hostViewController: UIViewController? = nil
    ) -> ApplePayProvider {
        ApplePayProvider(
            context: PaymentContext(
                session: mockSession,
                hostViewController: hostViewController,
                apiClient: apiClient
            ),
            controllerFactory: mockFactory
        )
    }

    private func withSheet(
        _ body: (OpenApplePaySheet) async throws -> Void
    ) async throws {
        let provider = makeProvider()
        let gate = SheetGate()
        provider.onFlowSuspended = { gate.open() }
        let task = Task { await provider.startPayment() }
        await gate.wait()

        let sheet: OpenApplePaySheet
        do {
            let controller = try XCTUnwrap(mockFactory.lastController)
            sheet = OpenApplePaySheet(provider: provider, controller: controller, task: task)
        } catch {
            if let controller = mockFactory.lastController {
                await provider.handleControllerDidFinish(controller)
            }
            _ = await task.value
            throw error
        }

        do {
            try await body(sheet)
            _ = await sheet.finish()
        } catch {
            _ = await sheet.finish()
            throw error
        }
    }

    private func makeDummyPaymentRequest() -> PKPaymentRequest {
        let dummyRequest = PKPaymentRequest()
        dummyRequest.merchantIdentifier = "merchant.com.test"
        dummyRequest.countryCode = "US"
        dummyRequest.currencyCode = "USD"
        dummyRequest.supportedNetworks = [.visa]
        dummyRequest.merchantCapabilities = .threeDSecure
        dummyRequest.paymentSummaryItems = [
            PKPaymentSummaryItem(label: "Test", amount: NSDecimalNumber(string: "10.00"))
        ]
        return dummyRequest
    }

    private func makeConfirmResponse(
        paymentConsentId: String? = nil,
        paymentIntent: PaymentIntent? = nil
    ) -> ConfirmCheckoutResponse {
        ConfirmCheckoutResponse(
            amount: 10,
            currency: "USD",
            status: .completed,
            paymentStatus: .paid,
            paymentIntent: paymentIntent,
            paymentConsentId: paymentConsentId
        )
    }

    private func makeCheckoutResponse(
        paymentConsentId: String? = nil,
        paymentIntent: PaymentIntent? = nil
    ) -> CheckoutSessionResponse {
        CheckoutSessionResponse(
            sellerId: "seller",
            uiMode: "HOSTED",
            mode: .payment,
            status: .requested,
            expiresAt: "2026-10-26T00:00:00Z",
            configuration: .init(),
            dataCollection: .init(),
            amount: Decimal(string: "10.00"),
            currency: "USD",
            ipCountryCode: "US",
            clientSecret: "pa-secret",
            customerId: "cus_123",
            paymentConsentId: paymentConsentId,
            paymentIntent: paymentIntent
        )
    }

    private func stateName(_ state: ApplePayProvider.PaymentState) -> String {
        switch state {
        case .notPresented: return "notPresented"
        case .notStarted: return "notStarted"
        case .pending: return "pending"
        case .complete: return "complete"
        }
    }

    private func waitUntilPending(_ provider: ApplePayProvider) async {
        let deadline = Date().addingTimeInterval(1)
        while Date() < deadline {
            if case .pending = provider.paymentState { return }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTFail("Timed out waiting for pending, got \(stateName(provider.paymentState))")
    }
}

@MainActor
private final class OpenApplePaySheet {
    let provider: ApplePayProvider
    let controller: MockPaymentAuthorizationController
    private let task: Task<PaymentResult, Never>
    private var didDismiss = false

    init(provider: ApplePayProvider,
         controller: MockPaymentAuthorizationController,
         task: Task<PaymentResult, Never>) {
        self.provider = provider
        self.controller = controller
        self.task = task
    }

    func acknowledgeDismiss() {
        didDismiss = true
    }

    func finish() async -> PaymentResult {
        if !didDismiss {
            didDismiss = true
            await provider.handleControllerDidFinish(controller)
        }
        return await task.value
    }
}

@MainActor
private final class SheetGate {
    private var continuation: CheckedContinuation<Void, Never>?
    private var isOpen = false

    func open() {
        if isOpen { return }
        isOpen = true
        let continuation = continuation
        self.continuation = nil
        continuation?.resume()
    }

    func wait() async {
        if isOpen { return }
        await withCheckedContinuation { continuation in
            if isOpen {
                continuation.resume()
            } else {
                self.continuation = continuation
            }
        }
    }
}
