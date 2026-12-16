//
//  PaymentContext.swift
//  AirwallexCore
//
//  Created by Weiping Li on 29/9/26.
//  Copyright © 2026 Airwallex. All rights reserved.
//

import UIKit

public final class PaymentContext {
    /// Analytics collection. Defaults to `true`. Turning this off skips tracker events.
    /// Set with `configure(mode:baseURL:isAnalyticsEnabled:isLocalLogFileEnabled:)`.
    public private(set) static var isAnalyticsEnabled = true

    /// Writes SDK logs to Documents/AirwallexSDK.log. Defaults to `false`.
    /// Set with `configure(mode:baseURL:isAnalyticsEnabled:isLocalLogFileEnabled:)`.
    public private(set) static var isLocalLogFileEnabled = false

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
    /// Calling it after the SDK has been initialized throws `AirwallexError` with `.alreadyInitialized`.
    public static func configure(
        mode: SDKMode,
        baseURL: URL? = nil,
        isAnalyticsEnabled: Bool = true,
        isLocalLogFileEnabled: Bool = false
    ) throws(AirwallexError) {
        if didInitialize {
            let error = AirwallexError(
                code: .alreadyInitialized,
                message: "PaymentContext.configure cannot be called after the SDK has been initialized."
            )
            AnalyticsSession.log(error: error)
            throw error
        }
        self.mode = mode
        self.baseURL = baseURL
        self.isAnalyticsEnabled = isAnalyticsEnabled
        self.isLocalLogFileEnabled = isLocalLogFileEnabled
    }

    /// Starts the analytics tracker and Risk SDK once, using `mode`.
    package static func initializeIfNeeded() {
        guard !didInitialize else { return }
        didInitialize = true
        AnalyticsLogger.shared.updateTracker(mode: mode)
        RiskLauncher.startIfNeeded(mode: mode, clientSecret: nil)
    }

    /// Clears the environment and the initialization flag so tests can call `configure` again.
    package static func resetConfigurationForTesting() {
        mode = .production
        baseURL = nil
        isAnalyticsEnabled = true
        isLocalLogFileEnabled = false
        didInitialize = false
    }

    /// Set by `AirwallexPayment` to inject the provider factory. Stored here so it dies with the context.
    package var providerFactoryBox: Any?

    package let session: Session
    package let analytics = AnalyticsSession()
    private weak var storedHostViewController: UIViewController?
    /// View controller used to present 3DS, CVC, redirects, and Apple Pay.
    /// When unset, presentation uses the top-most view controller.
    public package(set) var hostViewController: UIViewController? {
        get { storedHostViewController ?? UIViewController.topMost }
        set { storedHostViewController = newValue }
    }

    package let internalAPIClient: any InternalAPIClientProtocol
    public var apiClient: any APIClientProtocol { internalAPIClient }

    /// Creates a payment context for an intent session.
    public convenience init(session: Session, hostViewController: UIViewController? = nil) {
        self.init(session: session, hostViewController: hostViewController, apiClient: nil)
    }

    /// Creates a payment context for a checkout session.
    ///
    /// The checkout session stays unloaded until the first confirm call or payment UI load.
    public convenience init(
        checkoutToken: String,
        applePayOptions: ApplePayOptions? = nil,
        hostViewController: UIViewController? = nil
    ) {
        self.init(
            session: Session(checkoutToken: checkoutToken, applePayOptions: applePayOptions),
            hostViewController: hostViewController,
            apiClient: nil
        )
    }

    package init(
        session: Session,
        hostViewController: UIViewController? = nil,
        apiClient: (any InternalAPIClientProtocol)? = nil
    ) {
        self.session = session
        self.storedHostViewController = hostViewController
        Self.initializeIfNeeded()
        if let secret = session.clientSecret {
            Self.updateAccountID(from: secret)
        }
        analytics.bindSession(session: session)
        self.internalAPIClient = apiClient ?? APIClient(
            baseURL: Self.resolveHost(Self.mode.defaultBaseURL, override: Self.baseURL),
            credential: { [session] kind in
                switch kind {
                case .clientSecret:
                    return session.clientSecret
                case .checkoutToken:
                    return session.checkoutToken
                }
            }
        )
    }

    @MainActor
    package func dismissPresented(animated: Bool = true) {
        hostViewController?.presentedViewController?.dismiss(animated: animated)
    }

    /// Ensures that a payment intent exists, creating it from the provider if necessary.
    ///
    /// A checkout session throws. It does not create a payment intent.
    /// When this creates a new intent, `paymentIntentId` is merged into the analytics session info.
    @discardableResult
    package func ensurePaymentIntent() async throws(AirwallexError) -> PaymentIntent {
        guard !session.isCheckoutSession else {
            throw AirwallexError(
                code: .invalidPaymentIntent,
                message: "Payment intent not available. Either provide a payment intent or a provider."
            )
        }
        if let paymentIntent = session.paymentIntent {
            Self.updateAccountID(from: paymentIntent.clientSecret)
            return paymentIntent
        }

        guard let provider = session.paymentIntentProvider else {
            throw AirwallexError(
                code: .invalidPaymentIntent,
                message: "Payment intent not available. Either provide a payment intent or a provider."
            )
        }

        let intent: PaymentIntent
        do {
            intent = try await provider.createPaymentIntent()
        } catch {
            throw AirwallexError(
                code: .intentCreationFailed,
                message: error.localizedDescription,
                underlyingError: error
            )
        }

        guard intent.customerId == provider.customerId else {
            throw AirwallexError(
                code: .invalidPaymentIntent,
                message: "PaymentIntent customerId does not match PaymentIntentProvider.customerId"
            )
        }
        guard intent.currency == provider.currency else {
            throw AirwallexError(
                code: .invalidPaymentIntent,
                message: "PaymentIntent currency does not match PaymentIntentProvider.currency"
            )
        }
        guard intent.amount == provider.amount else {
            throw AirwallexError(
                code: .invalidPaymentIntent,
                message: "PaymentIntent amount does not match PaymentIntentProvider.amount"
            )
        }

        if let currency = session.paymentConsentOptions?.termsOfUse?.paymentCurrency,
           currency != intent.currency {
            throw AirwallexError(
                code: .invalidSession,
                message: "There is a currency mismatch between the payment intent and the terms of use"
            )
        }

        session.paymentIntent = intent
        Self.updateAccountID(from: intent.clientSecret)
        analytics.bindSessionFields([.paymentIntentId: intent.id])
        return intent
    }

    /// Loads `POST /checkout_sessions/request` once and stores the response on `session`.
    ///
    /// Throws when the session has no checkout token. An already loaded checkout session returns the stored response.
    /// A failed request leaves `checkoutSession` nil so the next call can retry.
    @discardableResult
    package func ensureCheckoutSession() async throws(AirwallexError) -> CheckoutSessionResponse {
        guard session.isCheckoutSession else {
            throw AirwallexError(
                code: .invalidCheckoutSession,
                message: "Checkout token required"
            )
        }
        if let checkoutSession = session.checkoutSession {
            return checkoutSession
        }
        return try await refreshCheckoutSession()
    }

    /// Loads the checkout session from the server and stores the response on `session`.
    ///
    /// Uses `POST /checkout_sessions/request` on initial load and `GET /checkout_sessions`
    /// to refresh an already-loaded session. A failed request leaves any previously cached
    /// `checkoutSession` intact.
    @discardableResult
    package func refreshCheckoutSession() async throws(AirwallexError) -> CheckoutSessionResponse {
        guard session.isCheckoutSession else {
            throw AirwallexError(
                code: .invalidCheckoutSession,
                message: "Checkout token required"
            )
        }
        let response: CheckoutSessionResponse
        if session.checkoutSession == nil {
            response = try await internalAPIClient.requestCheckoutSession()
        } else {
            response = try await internalAPIClient.retrieveCheckoutSession()
        }
        try response.validateSupportedCheckout()
        session.apply(response)
        if let clientSecret = response.clientSecret, !clientSecret.isEmpty {
            Self.updateAccountID(from: clientSecret)
        }
        analytics.bindSession(session: session)
        return response
    }

    private static func updateAccountID(from clientSecret: String?) {
        let accountID = JWTDecoder.accountID(from: clientSecret)
        RiskLauncher.setAccountID(accountID)
        AnalyticsLogger.shared.setAccountID(accountID)
    }

    /// Confirms a checkout session, stores the result on `session`, and updates analytics session info.
    package func confirmCheckoutSession(
        _ request: ConfirmPaymentRequest
    ) async throws(AirwallexError) -> ConfirmCheckoutResponse {
        let response = try await internalAPIClient.confirmCheckoutSession(request)
        session.apply(response)
        bindPaymentIntentIdIfPresent()
        return response
    }

    /// Merges `paymentIntentId` into analytics session info when non-empty.
    package func bindPaymentIntentIdIfPresent(_ id: String? = nil) {
        let resolvedId = id ?? session.paymentIntentId
        guard let resolvedId, !resolvedId.isEmpty else { return }
        analytics.bindSessionFields([.paymentIntentId: resolvedId])
    }

    package static func resolveHost(_ defaultURL: URL, override: URL?) -> URL {
        if let override {
            return override.appendingPathComponent("")
        }
        return defaultURL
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
