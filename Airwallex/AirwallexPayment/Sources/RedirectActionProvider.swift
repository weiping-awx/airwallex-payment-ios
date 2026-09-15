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
import UIKit

/// Opens the redirect URL from a next action.
///
/// The ObjC runtime name must stay `AWXRedirectActionProvider` so
/// `NSClassFromString(@"AWXRedirectActionProvider")` in `ClassToHandleNextActionForType`
/// (`AWXConstants.m`) can still discover and instantiate this class.
@objc(AWXRedirectActionProvider)
@objcMembers
class RedirectActionProvider: AWXDefaultActionProvider {
    /// Test seam so unit tests can stub URL opening without mocking `UIApplication`.
    var openURL: (URL, @escaping (Bool) -> Void) -> Void = { url, completion in
        UIApplication.shared.open(url, options: [:], completionHandler: completion)
    }

    override func handle(_ nextAction: AWXConfirmPaymentNextAction) {
        if delegate?.responds(
            to: #selector(AWXProviderDelegate.provider(_:shouldPresent:forceToDismiss:withAnimation:))
        ) == true {
            delegate?.provider?(self, shouldPresent: nil, forceToDismiss: true, withAnimation: true)
        }

        guard let urlString = nextAction.url, let url = URL(string: urlString) else {
            return
        }
        open(url, fallbackURL: nextAction.fallbackUrl.flatMap(URL.init(string:)))
    }

    func open(_ url: URL, fallbackURL: URL?) {
        openURL(url) { [weak self] success in
            guard let self else { return }
            if success {
                self.handleRedirectionSuccess(url)
                return
            }
            guard let fallbackURL else {
                self.handleRedirectionFail(url)
                return
            }
            self.openURL(fallbackURL) { fallbackSuccess in
                if fallbackSuccess {
                    self.handleRedirectionSuccess(fallbackURL)
                } else {
                    self.handleRedirectionFail(fallbackURL)
                }
            }
        }
    }

    func handleRedirectionSuccess(_ url: URL) {
        delegate?.provider(self, didCompleteWith: .inProgress, error: nil)
        debugLog("Delegate: \(String(describing: delegate.map { type(of: $0) })), provider:didCompleteWithStatus:error: \(AirwallexPaymentStatus.inProgress.rawValue)")
        AnalyticsLogger.shared().logPageView(withName: "payment_redirect", additionalInfo: ["url": url.absoluteString])
    }

    func handleRedirectionFail(_ url: URL) {
        let info: [String: Any] = [
            NSLocalizedDescriptionKey: "Redirect to app failed.",
            NSURLErrorKey: url.absoluteString
        ]
        let error = NSError(domain: AWXSDKErrorDomain, code: -1, userInfo: info)
        delegate?.provider(self, didCompleteWith: .failure, error: error)
        debugLog("Delegate: \(String(describing: delegate.map { type(of: $0) })), provider:didCompleteWithStatus:error: \(AirwallexPaymentStatus.failure.rawValue)  \(error.localizedDescription)")
        AnalyticsLogger.shared().logError(withName: "payment_redirect", additionalInfo: info)
    }
}
