import AirwallexCore
#if canImport(AirwallexCoreSwift)
import AirwallexCoreSwift
#endif
@testable import AirwallexPayment
import PassKit
import UIKit
import XCTest

@MainActor
class ApplePayProviderTests: XCTestCase {

    private var mockPaymentIntent: AWXPaymentIntent!
    private var mockSession: Session!
    private var mockApiClient: AWXAPIClient!
    private var mockFactory: MockPaymentAuthorizationControllerFactory!

    override func setUp() {
        super.setUp()
        mockFactory = MockPaymentAuthorizationControllerFactory()

        let paymentIntent = AWXPaymentIntent()
        paymentIntent.id = "test_intent_id"
        paymentIntent.amount = NSDecimalNumber(string: "10.00")
        paymentIntent.currency = "USD"
        paymentIntent.clientSecret = "mock_client_secret"
        mockPaymentIntent = paymentIntent

        let applePayOptions = AWXApplePayOptions(merchantIdentifier: "merchant.com.test")
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            applePayOptions: applePayOptions,
            returnURL: "https://example.com"
        )
        mockSession = session

        let sessionConfiguration = URLSessionConfiguration.ephemeral
        sessionConfiguration.protocolClasses = [MockURLProtocol.self]
        let clientConfiguration = AWXAPIClientConfiguration()
        clientConfiguration.sessionConfiguration = sessionConfiguration
        mockApiClient = AWXAPIClient(configuration: clientConfiguration)
    }

    override func tearDown() {
        super.tearDown()
        MockURLProtocol.resetMockResponses()
    }

    private func makeProvider() -> ApplePayProvider {
        ApplePayProvider(
            context: PaymentContext(
                session: mockSession,
                hostViewController: nil,
                apiClient: mockApiClient
            ),
            controllerFactory: mockFactory
        )
    }

    // MARK: - Initialization Tests

    func testInitialization() {
        let provider = makeProvider()

        XCTAssertNil(provider.delegate)
        XCTAssertTrue(provider.session === mockSession)
        XCTAssertTrue(provider.apiClient === mockApiClient)
    }

    // MARK: - canHandle Static Method Tests

    func testCanHandleWithValidSession() {
        let methodType = AWXPaymentMethodType()
        methodType.name = AWXApplePayKey

        XCTAssertTrue(ApplePayProvider.canHandle(mockSession, paymentMethod: methodType))
    }

    func testCanHandleWithInvalidSession() {
        let methodType = AWXPaymentMethodType()
        methodType.name = AWXApplePayKey

        let sessionWithoutApplePay = Session(paymentIntent: mockPaymentIntent, countryCode: "US")
        XCTAssertFalse(ApplePayProvider.canHandle(sessionWithoutApplePay, paymentMethod: methodType))
    }

    // MARK: - Payment status handling

    func testStartPaymentWithMissingApplePayOptions() async {
        mockSession.applePayOptions = nil

        let provider = makeProvider()
        let result = await provider.startPayment()

        XCTAssertEqual(result.status, .failure)
        XCTAssertTrue(result.error is ApplePayProvider.ValidationError)
    }

    func testStartPaymentPresentation() async {
        mockFactory.shouldSucceedPresentation = true

        let provider = makeProvider()
        async let paymentResult = provider.startPayment()
        await waitUntil { if case .notStarted = provider.paymentState { return true } else { return false } }

        XCTAssertNotNil(mockFactory.lastRequest)
        XCTAssertEqual(mockFactory.lastController?.presentCalled, true)
        guard case .notStarted = provider.paymentState else {
            XCTFail("Expected notStarted, got \(provider.paymentState)")
            return
        }

        guard let controller = mockFactory.lastController else {
            XCTFail("Controller not created")
            return
        }
        await provider.handleControllerDidFinish(controller)
        let result = await paymentResult
        XCTAssertEqual(result.status, .cancel)
    }

    func testStartPaymentPresentationFailure() async {
        mockFactory.shouldSucceedPresentation = false

        let provider = makeProvider()
        let result = await provider.startPayment()

        XCTAssertNotNil(mockFactory.lastRequest)
        XCTAssertEqual(mockFactory.lastController?.presentCalled, true)
        XCTAssertEqual(result.status, .failure)
        XCTAssertEqual(result.error?.localizedDescription, "Failed to present Apple Pay Controller.")
        guard case .notPresented = provider.paymentState else {
            XCTFail("Expected notPresented, got \(provider.paymentState)")
            return
        }
    }

    func testDidAuthorizePaymentSuccess() async {
        mockFactory.shouldSucceedPresentation = true

        let provider = makeProvider()
        guard case .notPresented = provider.paymentState else {
            XCTFail("Expected notPresented, got \(provider.paymentState)")
            return
        }

        async let paymentResult = provider.startPayment()
        await waitUntil { if case .notStarted = provider.paymentState { return true } else { return false } }

        guard case .notStarted = provider.paymentState else {
            XCTFail("Expected notStarted, got \(provider.paymentState)")
            return
        }

        guard let controller = mockFactory.lastController else {
            XCTFail("Controller not created")
            return
        }
        XCTAssertNotNil(mockFactory.lastRequest)
        XCTAssertEqual(controller.presentCalled, true)

        MockURLProtocol.mockSuccess()
        _ = await provider.handleControllerDidAuthorize(payment: MockPKPayment())
        await provider.handleControllerDidFinish(controller)

        let result = await paymentResult
        XCTAssertEqual(result.status, .success)
        guard case .complete = provider.paymentState else {
            XCTFail("Expected complete, got \(provider.paymentState)")
            return
        }
    }

    func testDidAuthorizePaymentFailure() async {
        mockFactory.shouldSucceedPresentation = true

        let provider = makeProvider()
        async let paymentResult = provider.startPayment()
        await waitUntil { if case .notStarted = provider.paymentState { return true } else { return false } }

        guard case .notStarted = provider.paymentState else {
            XCTFail("Expected notStarted, got \(provider.paymentState)")
            return
        }

        guard let controller = mockFactory.lastController else {
            XCTFail("Controller not created")
            return
        }

        let mockPayment = MockPKPayment(token: MockPKPaymentToken())
        MockURLProtocol.mockFailure()
        _ = await provider.handleControllerDidAuthorize(payment: mockPayment)
        await provider.handleControllerDidFinish(controller)

        let result = await paymentResult
        XCTAssertEqual(result.status, .failure)
        XCTAssertNotNil(result.error)
        guard case .complete = provider.paymentState else {
            XCTFail("Expected complete, got \(provider.paymentState)")
            return
        }
    }

    func testCancelledPayment() async {
        mockFactory.shouldSucceedPresentation = true

        let provider = makeProvider()
        async let paymentResult = provider.startPayment()
        await waitUntil { if case .notStarted = provider.paymentState { return true } else { return false } }

        guard case .notStarted = provider.paymentState else {
            XCTFail("Expected notStarted, got \(provider.paymentState)")
            return
        }

        guard let controller = mockFactory.lastController else {
            XCTFail("Controller not created")
            return
        }
        XCTAssertEqual(controller.presentCalled, true)

        await provider.handleControllerDidFinish(controller)
        let result = await paymentResult
        XCTAssertTrue(controller.dismissCalled)
        XCTAssertEqual(result.status, .cancel)
    }

    func testPaymentSheetDismissedInPendingStatus() async {
        mockFactory.shouldSucceedPresentation = true

        let provider = makeProvider()
        async let paymentResult = provider.startPayment()
        await waitUntil { if case .notStarted = provider.paymentState { return true } else { return false } }

        guard case .notStarted = provider.paymentState else {
            XCTFail("Expected notStarted, got \(provider.paymentState)")
            return
        }

        guard let controller = mockFactory.lastController else {
            XCTFail("Controller not created")
            return
        }

        MockURLProtocol.mockSlowResponse(delay: 1_000_000_000)
        async let confirmResult = provider.handleControllerDidAuthorize(payment: MockPKPayment())

        await waitUntil { if case .pending = provider.paymentState { return true } else { return false } }
        guard case .pending = provider.paymentState else {
            XCTFail("Expected pending, got \(provider.paymentState)")
            return
        }
        await provider.handleControllerDidFinish(controller)
        XCTAssertTrue(controller.dismissCalled)

        _ = await confirmResult
        let result = await paymentResult
        XCTAssertEqual(result.status, .success)
        guard case .complete = provider.paymentState else {
            XCTFail("Expected complete, got \(provider.paymentState)")
            return
        }
    }

    func testStartPaymentFailsWhenViewControllerInitializationFails() async {
        mockSession.applePayOptions?.supportedNetworks = []

        let provider = makeProvider()
        let result = await provider.startPayment()

        XCTAssertEqual(result.status, .failure)
        XCTAssertEqual(result.error?.localizedDescription, "Failed to initialize Apple Pay Controller.")
    }

    func testPresentationWindowPrefersHostViewControllerWindow() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 568))
        let host = UIViewController()
        window.rootViewController = host
        window.makeKeyAndVisible()

        let provider = ApplePayProvider(
            context: PaymentContext(
                session: mockSession,
                hostViewController: host,
                apiClient: mockApiClient
            ),
            controllerFactory: mockFactory
        )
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

    private func waitUntil(
        timeout: TimeInterval = 2,
        _ condition: @escaping () -> Bool
    ) async {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition(), Date() < deadline {
            await Task.yield()
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        if !condition() {
            XCTFail("Timed out waiting for Apple Pay provider state")
        }
    }
}
