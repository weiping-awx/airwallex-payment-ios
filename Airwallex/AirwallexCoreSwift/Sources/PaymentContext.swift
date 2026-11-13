//
//  PaymentContext.swift
//  AirwallexCoreSwift
//
//  Created by Weiping Li on 29/9/26.
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import UIKit

public final class PaymentContext {
    /// Thrown when `configure(mode:baseURL:)` is called after the SDK has started.
    public enum ConfigurationError: Error, LocalizedError, Equatable {
        /// Risk and the analytics tracker already started with the current environment.
        case alreadyInitialized

        public var errorDescription: String? {
            switch self {
            case .alreadyInitialized:
                return "PaymentContext.configure cannot be called after the SDK has been initialized."
            }
        }
    }

    /// Analytics collection. Defaults to `true`. Turning this off skips tracker events, console logs, and the local file.
    public static var isAnalyticsEnabled = true

    /// Writes SDK logs to Documents/AirwallexSDK.log. Defaults to `false`.
    public static var isLocalLogFileEnabled = false

    /// Airwallex environment used to resolve the API host. Defaults to production.
    /// Set with `configure(mode:baseURL:)`.
    public private(set) static var mode: SDKMode = .production

    /// Optional API host. When nil, requests use the host for `mode`.
    /// Set with `configure(mode:baseURL:)`.
    public private(set) static var baseURL: URL?

    private static var didInitialize = false

    /// Stores the process-wide environment.
    ///
    /// Calling this again before any `PaymentContext` is created replaces `mode` and `baseURL`.
    /// Calling it after `initializeIfNeeded()` has run throws `ConfigurationError.alreadyInitialized`.
    public static func configure(
        mode: SDKMode,
        baseURL: URL? = nil,
        isAnalyticsEnabled: Bool = true,
        isLocalLogFileEnabled: Bool = false
    ) throws {
        if didInitialize {
            throw ConfigurationError.alreadyInitialized
        }
        self.mode = mode
        self.baseURL = baseURL
        self.isAnalyticsEnabled = isAnalyticsEnabled
        self.isLocalLogFileEnabled = isLocalLogFileEnabled
    }

    /// Starts the analytics tracker and Risk SDK once, using `mode`.
    public static func initializeIfNeeded() {
        guard !didInitialize else { return }
        didInitialize = true
        AnalyticsLogger.shared.updateTracker(mode: mode)
        RiskLauncher.startIfNeeded(mode: mode, clientSecret: nil)
    }

    /// Clears the environment and the initialization flag so tests can call `configure` again.
    package static func resetConfigurationForTesting() {
        mode = .production
        baseURL = nil
        didInitialize = false
    }

    /// Set by `AirwallexPayment` to inject the provider factory. Stored here so it dies with the context.
    package var providerFactoryBox: Any?

    package let session: Session
    private weak var storedHostViewController: UIViewController?
    /// View controller used to present 3DS, redirects, and Apple Pay when no payment sheet is on screen.
    /// When unset, presentation uses the top-most view controller.
    public package(set) var hostViewController: UIViewController? {
        get { storedHostViewController ?? UIViewController.topMost }
        set { storedHostViewController = newValue }
    }

    /// Payment sheet view controller while that sheet is on screen. `PaymentSheet` sets and clears this.
    package weak var paymentUIViewController: UIViewController?

    /// Presents 3DS, CVC, and redirects from the payment sheet when it is on screen, otherwise from `hostViewController`.
    package var presentingViewController: UIViewController? {
        paymentUIViewController ?? hostViewController
    }
    public let apiClient: any APIClientProtocol

    /// Creates a payment context for an intent session or a checkout session.
    ///
    /// A checkout session stays unloaded until the first confirm call or payment UI load.
    public convenience init(session: Session, hostViewController: UIViewController? = nil) {
        self.init(session: session, hostViewController: hostViewController, apiClient: nil)
    }

    package init(
        session: Session,
        hostViewController: UIViewController? = nil,
        apiClient: (any APIClientProtocol)? = nil
    ) {
        self.session = session
        self.storedHostViewController = hostViewController
        Self.initializeIfNeeded()
        if let secret = session.clientSecret {
            ClientSecret.update(secret)
        }
        self.apiClient = apiClient ?? APIClient(
            baseURL: Self.resolveHost(Self.mode.defaultBaseURL, override: Self.baseURL),
            checkoutBaseURL: Self.resolveHost(Self.mode.checkoutBaseURL, override: Self.baseURL),
            credential: { [session] kind in
                switch kind {
                case .clientSecret:
                    return session.clientSecret
                case .checkoutToken:
                    return session.checkoutToken
                }
            },
            onAPIError: Self.logAPIError
        )
    }

    @MainActor
    package func dismissPresented(animated: Bool = true) {
        presentingViewController?.presentedViewController?.dismiss(animated: animated)
    }

    /// Ensures that a payment intent exists, creating it from the provider if necessary.
    ///
    /// A checkout session throws. It does not create a payment intent.
    /// When this creates a new intent, `paymentIntentId` is merged into the analytics session info.
    @discardableResult
    package func ensurePaymentIntent() async throws -> PaymentIntent {
        guard !session.isCheckoutSession else {
            throw NSError(
                domain: AWXSDKErrorDomain,
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Payment intent not available. Either provide a payment intent or a provider."]
            )
        }
        if let paymentIntent = session.paymentIntent {
            ClientSecret.update(paymentIntent.clientSecret)
            return paymentIntent
        }

        guard let provider = session.paymentIntentProvider else {
            throw NSError(
                domain: AWXSDKErrorDomain,
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Payment intent not available. Either provide a payment intent or a provider."]
            )
        }

        let intent: PaymentIntent
        do {
            intent = try await provider.createPaymentIntent()
        } catch {
            AnalyticsLogger.shared.logError(
                withName: "ensure_intent",
                additionalInfo: ["message": error.localizedDescription]
            )
            throw error
        }

        assert(intent.customerId == provider.customerId)
        assert(intent.currency == provider.currency)
        assert(intent.amount == provider.amount.decimalValue)

        if let currency = session.paymentConsentOptions?.termsOfUse?.paymentCurrency {
            assert(currency == intent.currency)
        }

        session.paymentIntent = intent
        ClientSecret.update(intent.clientSecret)
        AnalyticsLogger.shared.bindSessionLevelInfo(["paymentIntentId": intent.id])
        return intent
    }

    /// Loads `POST /checkout_sessions/request` once and stores the response on `session`.
    ///
    /// Throws when the session has no checkout token. An already loaded checkout session returns the stored response.
    /// A failed request leaves `checkoutSession` nil so the next call can retry.
    @discardableResult
    package func ensureCheckoutSession() async throws -> CheckoutSessionResponse {
        guard session.isCheckoutSession else {
            throw Session.ValidationError.invalidCheckoutSession("Checkout token required")
        }
        if let checkoutSession = session.checkoutSession {
            return checkoutSession
        }
        let response = try await apiClient.requestCheckoutSession()
        try response.validateSupportedCheckout()
        session.apply(response)
        ClientSecret.update(response.clientSecret)
        return response
    }

    package static func resolveHost(_ defaultURL: URL, override: URL?) -> URL {
        if let override {
            return override.appendingPathComponent("")
        }
        return defaultURL
    }

    private static func logAPIError(
        request: APIRequest,
        errorResponse: APIErrorResponse,
        response: HTTPURLResponse?,
        networkError: Error?
    ) {
        AnalyticsLogger.shared.logRequestFailure(
            name: request.eventName,
            failure: HTTPErrorLog(
                requestID: request.requestId,
                url: response?.url,
                statusCode: response?.statusCode ?? -1,
                errorResponse: errorResponse,
                networkError: networkError
            )
        )
    }
}

package extension UIApplication {
    var activeKeyWindow: UIWindow? {
        connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }
    }
}

package extension UIViewController {
    static var topMost: UIViewController? {
        topMost(from: UIApplication.shared.activeKeyWindow?.rootViewController)
    }

    static func topMost(from rootViewController: UIViewController?) -> UIViewController? {
        if let presented = rootViewController?.presentedViewController {
            return topMost(from: presented)
        }
        if let navigationController = rootViewController as? UINavigationController {
            return topMost(from: navigationController.visibleViewController)
        }
        if let tabBarController = rootViewController as? UITabBarController {
            return topMost(from: tabBarController.selectedViewController)
        }
        return rootViewController
    }
}
