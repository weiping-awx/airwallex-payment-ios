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
    /// Analytics collection. Defaults to `true`. Turning this off skips tracker events, console logs, and the local file.
    public static var isAnalyticsEnabled = true

    /// Writes SDK logs to Documents/AirwallexSDK.log. Defaults to `false`.
    public static var isLocalLogFileEnabled = false

    package let session: Session
    private weak var storedHostViewController: UIViewController?
    /// View controller used to present 3DS, redirects, and Apple Pay.
    /// When unset, presentation uses the top-most view controller.
    public package(set) var hostViewController: UIViewController? {
        get { storedHostViewController ?? UIViewController.topMost }
        set { storedHostViewController = newValue }
    }
    public let apiClient: any APIClientProtocol

    /// Airwallex environment used to resolve the API host. Defaults to production.
    public let mode: AirwallexSDKMode

    /// Optional API host. When nil, `resolvedBaseURL` uses the host for `mode`.
    public let baseURL: URL?

    /// Host for API requests. Uses `baseURL` when set, otherwise the host for `mode`.
    public var resolvedBaseURL: URL {
        Self.resolveBaseURL(mode: mode, baseURL: baseURL)
    }

    public init(
        session: Session,
        hostViewController: UIViewController? = nil,
        mode: AirwallexSDKMode = .productionMode,
        baseURL: URL? = nil,
        apiClient: (any APIClientProtocol)? = nil
    ) {
        self.session = session
        self.storedHostViewController = hostViewController
        self.mode = mode
        self.baseURL = baseURL
        AnalyticsLogger.shared.updateTracker(mode: mode)
        RiskLauncher.startIfNeeded(mode: mode, clientSecret: session.paymentIntent?.clientSecret)
        if session.paymentIntent?.clientSecret != nil {
            ClientSecret.update(session.paymentIntent?.clientSecret)
        }
        let resolvedBaseURL = Self.resolveBaseURL(mode: mode, baseURL: baseURL)
        self.apiClient = apiClient ?? APIClient(
            baseURL: resolvedBaseURL,
            credential: { [session] kind in
                switch kind {
                case .clientSecret:
                    return session.paymentIntent?.clientSecret
                case .checkoutToken:
                    return session.checkoutToken
                }
            },
            onAPIError: { request, errorResponse, url, statusCode, networkError in
                AnalyticsLogger.shared.logRequestFailure(
                    name: request.eventName(),
                    failure: HTTPErrorLog(
                        requestID: request.requestId,
                        url: url,
                        statusCode: statusCode,
                        errorResponse: errorResponse,
                        networkError: networkError
                    )
                )
            }
        )
    }

    @MainActor
    package func dismissPresented(animated: Bool = true) {
        hostViewController?.presentedViewController?.dismiss(animated: animated)
    }

    /// Ensures that a payment intent exists, creating it from the provider if necessary.
    ///
    /// When this creates a new intent, `paymentIntentId` is merged into the analytics session info.
    @discardableResult
    package func ensurePaymentIntent() async throws -> AWXPaymentIntent {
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

        let intent: AWXPaymentIntent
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
        assert(intent.amount == provider.amount)

        if let currency = session.paymentConsentOptions?.termsOfUse?.paymentCurrency {
            assert(currency == intent.currency)
        }

        session.paymentIntent = intent
        ClientSecret.update(intent.clientSecret)
        AnalyticsLogger.shared.bindSessionLevelInfo(["paymentIntentId": intent.id])
        return intent
    }

    private static func resolveBaseURL(mode: AirwallexSDKMode, baseURL: URL?) -> URL {
        if let baseURL {
            return baseURL.appendingPathComponent("")
        }
        return mode.defaultBaseURL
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
