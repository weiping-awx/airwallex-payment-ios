//
//  RedirectActionProvider.swift
//  AirwallexPayment
//
//  Created by Weiping Li on 14/9/26.
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
#if canImport(AirwallexCoreSwift)
import AirwallexCoreSwift
#endif
import UIKit

/// Opens the redirect URL from a next action.
final class RedirectActionProvider: ActionProvider {
    /// Test seam so unit tests can stub URL opening without mocking `UIApplication`.
    var openURL: (URL) async -> Bool = { url in
        await UIApplication.shared.open(url)
    }
    private let context: PaymentContext

    init(context: PaymentContext) {
        self.context = context
    }

    func handleNextAction(_ nextAction: AWXConfirmPaymentNextAction) async -> ActionResult {
        context.dismissPresented()

        guard let urlString = nextAction.url, let url = URL(string: urlString) else {
            return .failure(
                NSError(
                    domain: AWXSDKErrorDomain,
                    code: AWXSDKErrorCode.internalError.rawValue,
                    userInfo: [NSLocalizedDescriptionKey: "Missing redirect URL."]
                )
            )
        }
        return await open(url, fallbackURL: nextAction.fallbackUrl.flatMap(URL.init(string:)))
    }

    func open(_ url: URL, fallbackURL: URL?) async -> ActionResult {
        if await openURL(url) {
            return handleRedirectionSuccess(url)
        }
        guard let fallbackURL else {
            return handleRedirectionFail(url)
        }
        if await openURL(fallbackURL) {
            return handleRedirectionSuccess(fallbackURL)
        }
        return handleRedirectionFail(fallbackURL)
    }

    func handleRedirectionSuccess(_ url: URL) -> ActionResult {
        SDKLogger.info("Redirect succeeded: \(url.absoluteString)")
        AnalyticsLogger.shared().logPageView(withName: "payment_redirect", additionalInfo: ["url": url.absoluteString])
        return .inProgress
    }

    func handleRedirectionFail(_ url: URL) -> ActionResult {
        let info: [String: Any] = [
            NSLocalizedDescriptionKey: "Redirect to app failed.",
            NSURLErrorKey: url.absoluteString
        ]
        let error = NSError(domain: AWXSDKErrorDomain, code: -1, userInfo: info)
        SDKLogger.error("Redirect failed: \(error.localizedDescription)")
        AnalyticsLogger.shared().logError(withName: "payment_redirect", additionalInfo: info)
        return .failure(error)
    }
}
