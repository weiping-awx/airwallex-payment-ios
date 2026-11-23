//
//  AirwallexErrorTests.swift
//  AirwallexCoreTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCore
import Foundation
import Testing

@Suite(.serialized)
struct AirwallexErrorTests {
    private let isolation = LoggingTestIsolation()

    init() {
        _ = isolation
    }

    @Test func localizedErrorAndCustomNSErrorBridging() {
        let underlying = URLError(.timedOut)
        let details = AirwallexError.APIDetails(
            requestName: "confirm_payment",
            statusCode: 402,
            code: "card_declined",
            message: "Your card was declined."
        )
        let error = AirwallexError(
            code: .apiError,
            message: "Your card was declined.",
            apiDetails: details,
            additionalInfo: [.request: "confirm_payment"],
            underlyingError: underlying
        )

        #expect(error.errorDescription == "Your card was declined.")
        #expect(error.localizedDescription == "Your card was declined.")
        #expect((error as any LocalizedError).errorDescription == "Your card was declined.")
        #expect(error.apiDetails == details)
        #expect(error.additionalInfo == [.request: "confirm_payment"])

        let nsError = error as NSError
        #expect(nsError.domain == AirwallexError.errorDomain)
        #expect(nsError.code == 7001)
        #expect(nsError.userInfo[NSLocalizedDescriptionKey] as? String == "Your card was declined.")
        #expect(nsError.userInfo[NSLocalizedFailureReasonErrorKey] as? String == "card_declined")
        #expect(nsError.userInfo["request"] as? String == "confirm_payment")
        #expect((nsError.userInfo[NSUnderlyingErrorKey] as? URLError)?.code == .timedOut)

        let nonAPIError = AirwallexError(code: .invalidCard, message: "Invalid card number") as NSError
        #expect(nonAPIError.userInfo[NSLocalizedFailureReasonErrorKey] as? String == "invalid_card")
    }

    @Test func predefinedErrorCodesHaveDistinctIntegers() {
        let predefinedCodes: [AirwallexError.Code] = [
            .alreadyInitialized,
            .invalidSession,
            .invalidPaymentIntent,
            .invalidCheckoutSession,
            .invalidCustomerId,
            .invalidAmount,
            .intentCreationFailed,
            .alreadyPresented,
            .invalidViewHierarchy,
            .invalidConfiguration,
            .noPaymentMethodsAvailable,
            .invalidPaymentMethod,
            .invalidCard,
            .invalidConsent,
            .invalidUserInput,
            .invalidApplePayConfiguration,
            .applePayNotSupported,
            .applePayPresentationFailed,
            .applePayTokenInvalid,
            .threeDSFailed,
            .redirectFailed,
            .weChatPayFailed,
            .unsupportedNextAction,
            .apiError,
            .networkError,
            .encodingError,
            .decodingError,
            .cancelled,
            .internalError
        ]

        let integerCodes = predefinedCodes.map(\.errorCode)
        #expect(Set(integerCodes).count == predefinedCodes.count)
        #expect(AirwallexError.Code(rawValue: "future_custom_code").errorCode == -1)
    }

    @Test func wrappingInitializerDoesNotDoubleWrapAirwallexError() {
        let originalLine = #line + 1
        let original = AirwallexError(code: .invalidConsent, message: "Consent ID required")
        let wrapped = AirwallexError(
            wrapping: original,
            defaultCode: .internalError,
            additionalInfo: [.status: "pending"]
        )
        #expect(wrapped.code == .invalidConsent)
        #expect(wrapped.message == "Consent ID required")
        #expect(wrapped.additionalInfo == [.status: "pending"])
        #expect(wrapped.underlyingError == nil)
        #expect(wrapped.line == originalLine)
        #expect(wrapped.file.hasSuffix("AirwallexErrorTests.swift"))

        let urlError = URLError(.cannotFindHost)
        let wrappedURL = AirwallexError(wrapping: urlError, defaultCode: .networkError)
        #expect(wrappedURL.code == .networkError)
        #expect((wrappedURL.underlyingError as? URLError)?.code == .cannotFindHost)
    }

    @Test func typedThrowsInfersAirwallexErrorAcrossMultipleCalls() {
        defer { PaymentContext.resetConfigurationForTesting() }
        PaymentContext.resetConfigurationForTesting()
        PaymentContext.initializeIfNeeded()

        do {
            try PaymentContext.configure(mode: .preview)
            Issue.record("Expected PaymentContext.configure to throw")
        } catch {
            let typedError: AirwallexError = error
            #expect(typedError.code == .alreadyInitialized)
        }
    }

    @Test func apiClientMapsServerErrorResponseToAPIDetails() async {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [ErrorStubURLProtocol.self]
        ErrorStubURLProtocol.handler = { request in
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 400,
                httpVersion: nil,
                headerFields: ["x-b3-traceid": "trace-abc"]
            )!
            let body = Data(#"{"code":"invalid_argument","message":"Invalid card number"}"#.utf8)
            return (response, body)
        }

        let client = APIClient(
            baseURL: URL(string: "https://api-staging.airwallex.com/")!,
            checkoutBaseURL: URL(string: "https://checkout-staging.airwallex.com/")!,
            credential: { _ in "secret" },
            urlSessionConfiguration: config
        )

        let error = await #expect(throws: AirwallexError.self) {
            _ = try await client.retrievePaymentIntent(RetrievePaymentIntentRequest(intentId: "int_123"))
        }
        #expect(error?.code == .apiError)
        #expect(error?.message == "Invalid card number")
        #expect(
            error?.apiDetails == .init(
                requestName: "retrieve_payment_intent",
                statusCode: 400,
                code: "invalid_argument",
                message: "Invalid card number",
                requestId: nil,
                traceId: "trace-abc",
                url: URL(string: "https://api-staging.airwallex.com/api/v1/pa/payment_intents/int_123")
            )
        )
    }

    @Test func apiClientMapsNetworkAndDecodingFailures() async {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [ErrorStubURLProtocol.self]

        let client = APIClient(
            baseURL: URL(string: "https://api-staging.airwallex.com/")!,
            checkoutBaseURL: URL(string: "https://checkout-staging.airwallex.com/")!,
            credential: { _ in "secret" },
            urlSessionConfiguration: config
        )

        ErrorStubURLProtocol.handler = { _ in
            throw URLError(.notConnectedToInternet)
        }
        let netError = await #expect(throws: AirwallexError.self) {
            _ = try await client.requestCheckoutSession()
        }
        #expect(netError?.code == .networkError)
        #expect((netError?.underlyingError as? URLError)?.code == .notConnectedToInternet)

        ErrorStubURLProtocol.handler = { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, Data("not-json".utf8))
        }
        let decodeError = await #expect(throws: AirwallexError.self) {
            _ = try await client.requestCheckoutSession()
        }
        #expect(decodeError?.code == .decodingError)
        #expect(decodeError?.underlyingError is DecodingError)
    }

    @Test func apiRequestMapsEncodingAndQueryFailuresToEncodingError() {
        let nonEncodable = StubAPIRequest(path: "/test", eventName: "stub_encode", stubPayload: Double.nan)
        let encodeError = #expect(throws: AirwallexError.self) {
            _ = try nonEncodable.encodedData()
        }
        #expect(encodeError?.code == .encodingError)
        #expect(encodeError?.additionalInfo == [.request: "stub_encode"])
        #expect(encodeError?.underlyingError != nil)

        let arrayPayload = StubAPIRequest(path: "/test", eventName: "stub_array", stubPayload: [1, 2])
        let arrayError = #expect(throws: AirwallexError.self) {
            _ = try arrayPayload.queryItems()
        }
        #expect(arrayError?.code == .encodingError)
        #expect(arrayError?.additionalInfo == [.request: "stub_array"])

        let nestedPayload = StubAPIRequest(path: "/test", eventName: "stub_nested", stubPayload: ["nested": ["a": 1]])
        let nestedError = #expect(throws: AirwallexError.self) {
            _ = try nestedPayload.queryItems()
        }
        #expect(nestedError?.code == .encodingError)
        #expect(nestedError?.additionalInfo == [.request: "stub_nested"])
    }

    @Test func apiClientMapsInvalidURLAndNonJSONServerErrors() async {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [ErrorStubURLProtocol.self]
        let client = APIClient(
            baseURL: URL(string: "https://api-staging.airwallex.com/")!,
            checkoutBaseURL: URL(string: "https://checkout-staging.airwallex.com/")!,
            credential: { _ in "secret" },
            urlSessionConfiguration: config
        )

        let badURLRequest = StubAPIRequest(path: "http://[invalid", eventName: "bad_url")
        let urlError = #expect(throws: AirwallexError.self) {
            _ = try client.makeURLRequest(for: badURLRequest)
        }
        #expect(urlError?.code == .encodingError)
        #expect(urlError?.additionalInfo == [.request: "bad_url"])

        ErrorStubURLProtocol.handler = { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 503, httpVersion: nil, headerFields: nil)!
            return (response, Data("Service Unavailable".utf8))
        }
        let serverError = await #expect(throws: AirwallexError.self) {
            _ = try await client.retrieveCheckoutSession()
        }
        #expect(serverError?.code == .apiError)
        #expect(serverError?.message == "Request failed with HTTP status 503.")
        #expect(serverError?.apiDetails?.statusCode == 503)
        #expect(serverError?.apiDetails?.code == nil)
        #expect(serverError?.apiDetails?.requestName == "retrieve_checkout_session")
    }

    @Test func apiClientProtocolMethodsPropagateTypedAirwallexError() async {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [ErrorStubURLProtocol.self]
        ErrorStubURLProtocol.handler = { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 400, httpVersion: nil, headerFields: nil)!
            return (response, Data(#"{"code":"bad_request","message":"Bad request"}"#.utf8))
        }
        let client = APIClient(
            baseURL: URL(string: "https://api-staging.airwallex.com/")!,
            checkoutBaseURL: URL(string: "https://checkout-staging.airwallex.com/")!,
            credential: { _ in "secret" },
            urlSessionConfiguration: config
        )

        let confirmIntentRequest = ConfirmPaymentRequest()
        confirmIntentRequest.paymentIntentId = "int_123"
        let confirmIntentError = await #expect(throws: AirwallexError.self) {
            _ = try await client.confirmPaymentIntent(confirmIntentRequest)
        }
        #expect(confirmIntentError?.code == .apiError)
        #expect(confirmIntentError?.apiDetails?.requestId == confirmIntentRequest.requestId)

        let confirmCheckoutRequest = ConfirmPaymentRequest()
        let confirmCheckoutError = await #expect(throws: AirwallexError.self) {
            _ = try await client.confirmCheckoutSession(confirmCheckoutRequest)
        }
        #expect(confirmCheckoutError?.code == .apiError)
        #expect(confirmCheckoutError?.apiDetails?.requestId == confirmCheckoutRequest.requestId)

        let methodTypesError = await #expect(throws: AirwallexError.self) {
            _ = try await client.getPaymentMethodTypes(GetPaymentMethodTypesRequest())
        }
        #expect(methodTypesError?.code == .apiError)

        let schemaError = await #expect(throws: AirwallexError.self) {
            _ = try await client.getPaymentMethodSchema(GetPaymentMethodSchemaRequest(name: "ideal"))
        }
        #expect(schemaError?.code == .apiError)

        let consentsError = await #expect(throws: AirwallexError.self) {
            _ = try await client.getPaymentConsents(GetPaymentConsentsRequest(customerId: "cus_123"))
        }
        #expect(consentsError?.code == .apiError)

        let disableRequest = DisablePaymentConsentRequest(id: "cst_123")
        let disableError = await #expect(throws: AirwallexError.self) {
            _ = try await client.disablePaymentConsent(disableRequest)
        }
        #expect(disableError?.code == .apiError)
        #expect(disableError?.apiDetails?.requestId == disableRequest.requestId)

        let banksError = await #expect(throws: AirwallexError.self) {
            _ = try await client.getAvailableBanks(GetAvailableBanksRequest(paymentMethodType: "ideal"))
        }
        #expect(banksError?.code == .apiError)
    }
}

private final class StubAPIRequest: APIRequest {
    private let stubPath: String
    private let stubEventName: String
    private let stubPayload: (any Encodable)?

    init(path: String, eventName: String, stubPayload: (any Encodable)? = nil) {
        self.stubPath = path
        self.stubEventName = eventName
        self.stubPayload = stubPayload
        super.init()
    }

    override var path: String { stubPath }
    override var eventName: String { stubEventName }
    override var payload: (any Encodable)? { stubPayload }
}

private final class ErrorStubURLProtocol: URLProtocol {
    nonisolated(unsafe) static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override static func canInit(with request: URLRequest) -> Bool { true }
    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
