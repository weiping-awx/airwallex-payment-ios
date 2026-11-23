//
//  AirwallexError.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// Standardized error type thrown and returned across Airwallex iOS SDK public APIs.
public struct AirwallexError: Error, LocalizedError, CustomNSError, Sendable {
    /// Error domain used when `AirwallexError` is bridged to `NSError`.
    public static let errorDomain = "com.airwallex.error"

    /// Identifies the category and specific reason for the failure.
    public let code: Code

    /// Descriptive, human-readable message explaining the failure.
    public let message: String

    /// Structured server error details when the failure originated from an Airwallex HTTP API response.
    public let apiDetails: APIDetails?

    /// Supplemental diagnostic key-value pairs (e.g., `.request`, `.url`) associated with the failure.
    package let additionalInfo: [AnalyticEvent.Fields: String]

    /// Original error that triggered this failure, if any.
    public let underlyingError: (any Error)?

    package let file: String
    package let function: String
    package let line: Int

    package init(
        code: Code,
        message: String,
        apiDetails: APIDetails? = nil,
        additionalInfo: [AnalyticEvent.Fields: String] = [:],
        underlyingError: (any Error)? = nil,
        file: String = #fileID,
        function: String = #function,
        line: Int = #line
    ) {
        self.code = code
        self.message = message
        self.apiDetails = apiDetails
        self.additionalInfo = additionalInfo
        self.underlyingError = underlyingError
        self.file = file
        self.function = function
        self.line = line
    }

    /// Converts an arbitrary error into an `AirwallexError` without double-wrapping an existing instance,
    /// preserving the original source location when `error` is already an `AirwallexError`.
    package init(
        wrapping error: any Error,
        defaultCode: Code = .internalError,
        additionalInfo: [AnalyticEvent.Fields: String] = [:],
        file: String = #fileID,
        function: String = #function,
        line: Int = #line
    ) {
        if let airwallexError = error as? AirwallexError {
            if additionalInfo.isEmpty {
                self = airwallexError
            } else {
                var merged = airwallexError.additionalInfo
                for (key, value) in additionalInfo {
                    merged[key] = value
                }
                self.init(
                    code: airwallexError.code,
                    message: airwallexError.message,
                    apiDetails: airwallexError.apiDetails,
                    additionalInfo: merged,
                    underlyingError: airwallexError.underlyingError,
                    file: airwallexError.file,
                    function: airwallexError.function,
                    line: airwallexError.line
                )
            }
        } else {
            self.init(
                code: defaultCode,
                message: error.localizedDescription,
                additionalInfo: additionalInfo,
                underlyingError: error,
                file: file,
                function: function,
                line: line
            )
        }
    }

    // MARK: - LocalizedError

    public var errorDescription: String? {
        // TODO: Provide localized user/UI-facing error messages here instead of raw developer/API messages.
        message
    }

    // MARK: - CustomNSError

    public var errorCode: Int {
        code.errorCode
    }

    public var errorUserInfo: [String: Any] {
        var info: [String: Any] = additionalInfo.reduce(into: [:]) { result, pair in
            result[pair.key.rawValue] = pair.value
        }
        info[NSLocalizedDescriptionKey] = message
        info[NSLocalizedFailureReasonErrorKey] = apiDetails?.code.flatMap { $0.isEmpty ? nil : $0 } ?? code.rawValue
        if let underlyingError {
            info[NSUnderlyingErrorKey] = underlyingError
        }
        return info
    }
}

public extension AirwallexError {
    /// Structured details extracted from an Airwallex API error response.
    struct APIDetails: Equatable, Sendable {
        /// Analytics request name identifying the API request (e.g., `"confirm_payment"`).
        package let requestName: String

        /// HTTP status code returned by the server.
        public let statusCode: Int

        /// Airwallex machine-readable error code, when provided by the server.
        public let code: String?

        /// Server-provided error message, when present.
        public let message: String?

        /// Client-generated request identifier sent with the API request, when applicable.
        public let requestId: String?

        /// Server trace identifier (`x-b3-traceid`), when present in response headers.
        public let traceId: String?

        /// Request URL returned by the HTTP response, when available.
        public let url: URL?

        package init(
            requestName: String,
            statusCode: Int,
            code: String? = nil,
            message: String? = nil,
            requestId: String? = nil,
            traceId: String? = nil,
            url: URL? = nil
        ) {
            self.requestName = requestName
            self.statusCode = statusCode
            self.code = code
            self.message = message
            self.requestId = requestId
            self.traceId = traceId
            self.url = url
        }
    }

    /// Extensible error code identifying the kind of SDK failure.
    struct Code: RawRepresentable, Hashable, Sendable {
        public let rawValue: String

        public init(rawValue: String) {
            self.rawValue = rawValue
        }

        // MARK: Configuration (1000s)

        /// `PaymentContext.configure` was called after the SDK had already initialized.
        public static let alreadyInitialized = Code(rawValue: "already_initialized")

        // MARK: Session & Intent (2000s)

        /// Session parameters or recurring consent options are invalid.
        public static let invalidSession = Code(rawValue: "invalid_session")
        /// Payment intent, intent ID, client secret, or intent provider is missing or invalid.
        public static let invalidPaymentIntent = Code(rawValue: "invalid_payment_intent")
        /// Checkout token is missing, session is unloaded, or checkout mode/type is unsupported.
        public static let invalidCheckoutSession = Code(rawValue: "invalid_checkout_session")
        /// Customer ID is missing or empty when required.
        public static let invalidCustomerId = Code(rawValue: "invalid_customer_id")
        /// Payment amount is invalid for the requested transaction mode.
        public static let invalidAmount = Code(rawValue: "invalid_amount")
        /// Merchant `PaymentIntentProvider.createPaymentIntent()` failed.
        public static let intentCreationFailed = Code(rawValue: "intent_creation_failed")

        // MARK: UI & Presentation (3000s)

        /// `PaymentSheet` is already presented.
        public static let alreadyPresented = Code(rawValue: "already_presented")
        /// Host view controller or required `UINavigationController` is unavailable.
        public static let invalidViewHierarchy = Code(rawValue: "invalid_view_hierarchy")
        /// UI configuration parameters (e.g., card brands or element type filter) are invalid.
        public static let invalidConfiguration = Code(rawValue: "invalid_configuration")
        /// No usable payment methods are available for the session.
        public static let noPaymentMethodsAvailable = Code(rawValue: "no_payment_methods_available")

        // MARK: Method, Card & Consent (4000s)

        /// Payment method type, schema, or supported card schemes are invalid.
        public static let invalidPaymentMethod = Code(rawValue: "invalid_payment_method")
        /// Card number, brand, expiry date, security code, or cardholder name failed validation.
        public static let invalidCard = Code(rawValue: "invalid_card")
        /// Payment consent or consent ID is invalid for the current transaction mode.
        public static let invalidConsent = Code(rawValue: "invalid_consent")
        /// Shopper form input failed client-side field validation.
        public static let invalidUserInput = Code(rawValue: "invalid_user_input")

        // MARK: Apple Pay (5000s)

        /// `ApplePayOptions`, merchant ID, or supported payment networks are missing or invalid.
        public static let invalidApplePayConfiguration = Code(rawValue: "invalid_apple_pay_configuration")
        /// Device cannot make Apple Pay payments or the transaction mode is unsupported by Apple Pay.
        public static let applePayNotSupported = Code(rawValue: "apple_pay_not_supported")
        /// Apple Pay authorization controller failed to initialize, present, or was invoked concurrently.
        public static let applePayPresentationFailed = Code(rawValue: "apple_pay_presentation_failed")
        /// Apple Pay payment token data could not be serialized.
        public static let applePayTokenInvalid = Code(rawValue: "apple_pay_token_invalid")

        // MARK: Next Actions (6000s)
        /// 3D Secure authentication or redirect failed.
        public static let threeDSFailed = Code(rawValue: "webview_redirect")
        /// External app or web redirect failed to open.
        public static let redirectFailed = Code(rawValue: "payment_redirect")
        /// WeChat Pay payload parsing or SDK request failed.
        public static let weChatPayFailed = Code(rawValue: "wechat_redirect")
        /// Server returned an unrecognized or unlinked `next_action` type.
        public static let unsupportedNextAction = Code(rawValue: "unsupported_next_action")

        // MARK: Networking & Serialization (7000s)

        /// Server returned a non-2xx HTTP API error response. Inspect `apiDetails`.
        public static let apiError = Code(rawValue: "api_error")
        /// Network transport failure (e.g., `URLError`). Inspect `underlyingError`.
        public static let networkError = Code(rawValue: "network_error")
        /// Request URL, query parameters, or JSON body failed to encode.
        public static let encodingError = Code(rawValue: "encoding_error")
        /// Response JSON body failed to decode.
        public static let decodingError = Code(rawValue: "decoding_error")

        // MARK: System & Fallback

        /// Operation was cancelled by the user.
        public static let cancelled = Code(rawValue: "cancelled")
        /// Unexpected internal SDK failure.
        public static let internalError = Code(rawValue: "internal_error")

        /// Integer code paired with `AirwallexError.errorDomain` when bridged to `NSError`.
        public var errorCode: Int {
            switch self {
            case .alreadyInitialized: 1001
            case .invalidSession: 2000
            case .invalidPaymentIntent: 2001
            case .invalidCheckoutSession: 2002
            case .invalidCustomerId: 2003
            case .invalidAmount: 2004
            case .intentCreationFailed: 2005
            case .alreadyPresented: 3001
            case .invalidViewHierarchy: 3002
            case .invalidConfiguration: 3003
            case .noPaymentMethodsAvailable: 3004
            case .invalidPaymentMethod: 4001
            case .invalidCard: 4002
            case .invalidConsent: 4003
            case .invalidUserInput: 4004
            case .invalidApplePayConfiguration: 5001
            case .applePayNotSupported: 5002
            case .applePayPresentationFailed: 5003
            case .applePayTokenInvalid: 5004
            case .threeDSFailed: 6001
            case .redirectFailed: 6002
            case .weChatPayFailed: 6003
            case .unsupportedNextAction: 6004
            case .apiError: 7001
            case .networkError: 7002
            case .encodingError: 7003
            case .decodingError: 7004
            case .cancelled: NSUserCancelledError
            case .internalError: -1
            default: -1
            }
        }
    }
}
