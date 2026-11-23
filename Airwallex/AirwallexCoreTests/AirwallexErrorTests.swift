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
}
